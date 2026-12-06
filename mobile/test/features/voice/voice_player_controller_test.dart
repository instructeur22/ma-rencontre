import 'dart:async';

import 'package:akwaba_mobile/core/config/app_config.dart';
import 'package:akwaba_mobile/features/voice/application/voice_player_controller.dart';
import 'package:akwaba_mobile/features/voice/data/voice_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

class MockAudioPlayerAdapter extends Mock implements AudioPlayerAdapter {}

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
  });

  group('VoicePlayerController', () {
    late MockAudioPlayerAdapter adapter;
    late StreamController<Duration> positionController;
    late StreamController<Duration?> durationController;
    late StreamController<PlayerState> playerStateController;
    late ProviderContainer container;

    setUp(() {
      adapter = MockAudioPlayerAdapter();
      positionController = StreamController<Duration>.broadcast();
      durationController = StreamController<Duration?>.broadcast();
      playerStateController = StreamController<PlayerState>.broadcast();

      when(() => adapter.positionStream)
          .thenAnswer((_) => positionController.stream);
      when(() => adapter.durationStream)
          .thenAnswer((_) => durationController.stream);
      when(() => adapter.playerStateStream)
          .thenAnswer((_) => playerStateController.stream);
      when(() => adapter.setUrl(any()))
          .thenAnswer((_) async => const Duration(seconds: 8));
      when(() => adapter.play()).thenAnswer((_) async {});
      when(() => adapter.pause()).thenAnswer((_) async {});
      when(() => adapter.stop()).thenAnswer((_) async {});
      when(() => adapter.seek(any())).thenAnswer((_) async {});
      when(() => adapter.dispose()).thenAnswer((_) async {});

      container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(const AppConfig.sandbox()),
          audioPlayerAdapterProvider.overrideWithValue(adapter),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await positionController.close();
      await durationController.close();
      await playerStateController.close();
    });

    test('resolves relative media URL, plays single active track, and switches tracks cleanly', () async {
      final controller = container.read(voicePlayerControllerProvider.notifier);

      await controller.play('aya', '/assets/audio/aya-voice.wav');
      verify(
        () => adapter.setUrl(
          'https://akwaba-api-oc6l.onrender.com/assets/audio/aya-voice.wav',
        ),
      ).called(1);
      verify(() => adapter.play()).called(1);

      var state = container.read(voicePlayerControllerProvider);
      expect(state.activeId, 'aya');
      expect(state.isPlaying, isTrue);
      expect(state.duration, const Duration(seconds: 8));

      // Tapping same active track pauses it
      await controller.play('aya', '/assets/audio/aya-voice.wav');
      verify(() => adapter.pause()).called(1);
      expect(container.read(voicePlayerControllerProvider).isPlaying, isFalse);

      // Switching to another track stops the previous one
      await controller.play('kouame', '/uploads/voices/kouame.m4a');
      verify(() => adapter.stop()).called(1);
      verify(
        () => adapter.setUrl(
          'https://akwaba-api-oc6l.onrender.com/uploads/voices/kouame.m4a',
        ),
      ).called(1);

      state = container.read(voicePlayerControllerProvider);
      expect(state.activeId, 'kouame');
      expect(state.isPlaying, isTrue);
    });

    test('playbackStream emits position >= 1.5s and completed events for Coup de Foudre Vocal', () async {
      final controller = container.read(voicePlayerControllerProvider.notifier);
      final emitted = <VoicePlaybackState>[];
      final sub = controller.playbackStream.listen(emitted.add);
      addTearDown(sub.cancel);

      await controller.play('aya_1', '/assets/audio/aya.wav');

      positionController.add(const Duration(milliseconds: 1600));
      await Future<void>.delayed(Duration.zero);

      expect(
        emitted.any((s) => s.activeId == 'aya_1' && s.hasUnlockedVocal),
        isTrue,
      );

      playerStateController.add(PlayerState(true, ProcessingState.completed));
      await Future<void>.delayed(Duration.zero);

      final finalState = container.read(voicePlayerControllerProvider);
      expect(finalState.completed, isTrue);
      expect(finalState.isPlaying, isFalse);
      expect(finalState.hasUnlockedVocal, isTrue);
    });

    test('handles setUrl errors gracefully without crashing', () async {
      when(() => adapter.setUrl(any())).thenThrow(Exception('network fail'));
      final controller = container.read(voicePlayerControllerProvider.notifier);

      await controller.play('broken', '/assets/audio/missing.wav');
      final state = container.read(voicePlayerControllerProvider);
      expect(state.isPlaying, isFalse);
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, isNotNull);
    });

    test('retrying same track after setUrl failure calls stop and setUrl again', () async {
      var attempts = 0;
      when(() => adapter.setUrl(any())).thenAnswer((_) async {
        attempts++;
        if (attempts == 1) {
          throw Exception('transient cold-start failure');
        }
        return const Duration(seconds: 5);
      });

      final controller = container.read(voicePlayerControllerProvider.notifier);

      await controller.play('track_retry', '/uploads/voices/test.m4a');
      var state = container.read(voicePlayerControllerProvider);
      expect(state.errorMessage, isNotNull);
      expect(state.isPlaying, isFalse);
      verifyNever(() => adapter.play());

      await controller.play('track_retry', '/uploads/voices/test.m4a');
      state = container.read(voicePlayerControllerProvider);
      expect(state.errorMessage, isNull);
      expect(state.isPlaying, isTrue);
      expect(state.duration, const Duration(seconds: 5));

      verify(() => adapter.stop()).called(1);
      verify(
        () => adapter.setUrl(
          'https://akwaba-api-oc6l.onrender.com/uploads/voices/test.m4a',
        ),
      ).called(2);
      verify(() => adapter.play()).called(1);
    });

    test('same-track resume and completed replay handle play/seek exceptions without wedging isPlaying', () async {
      final controller = container.read(voicePlayerControllerProvider.notifier);

      // Initial load & play succeeds, then pause
      await controller.play('track_err', '/assets/audio/aya.wav');
      await controller.play('track_err', '/assets/audio/aya.wav');
      expect(container.read(voicePlayerControllerProvider).isPlaying, isFalse);

      // Resume fails with StateError
      when(() => adapter.play()).thenThrow(StateError('Audio focus lost'));
      await controller.play('track_err', '/assets/audio/aya.wav');
      var state = container.read(voicePlayerControllerProvider);
      expect(state.isPlaying, isFalse);
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, 'Impossible de lire cette note vocale.');

      // Retry recovers via reload because errorMessage is non-null
      when(() => adapter.play()).thenAnswer((_) async {});
      await controller.play('track_err', '/assets/audio/aya.wav');
      state = container.read(voicePlayerControllerProvider);
      expect(state.isPlaying, isTrue);
      expect(state.errorMessage, isNull);

      // Completed state replay where seek throws
      playerStateController.add(PlayerState(true, ProcessingState.completed));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(voicePlayerControllerProvider).completed, isTrue);

      when(() => adapter.seek(Duration.zero))
          .thenThrow(StateError('Seek failed'));
      await controller.play('track_err', '/assets/audio/aya.wav');
      state = container.read(voicePlayerControllerProvider);
      expect(state.isPlaying, isFalse);
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, 'Impossible de lire cette note vocale.');
    });

    test('switching tracks recovers cleanly when _player.stop() throws', () async {
      final controller = container.read(voicePlayerControllerProvider.notifier);

      await controller.play('t1', '/assets/audio/aya.wav');
      expect(container.read(voicePlayerControllerProvider).activeId, 't1');
      expect(container.read(voicePlayerControllerProvider).isPlaying, isTrue);

      when(() => adapter.stop()).thenThrow(StateError('native stop failed'));

      await controller.play('t2', '/uploads/voices/kouame.m4a');

      final state = container.read(voicePlayerControllerProvider);
      expect(state.activeId, 't2');
      expect(state.isPlaying, isTrue);
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, isNull);
      verify(
        () => adapter.setUrl(
          'https://akwaba-api-oc6l.onrender.com/uploads/voices/kouame.m4a',
        ),
      ).called(1);

      // Direct stop() also resets state cleanly if _player.stop() throws
      await controller.stop();
      final stoppedState = container.read(voicePlayerControllerProvider);
      expect(stoppedState.activeId, isNull);
      expect(stoppedState.isPlaying, isFalse);
    });
  });
}
