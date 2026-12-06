import 'dart:async';

import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/features/voice/application/voice_player_controller.dart';
import 'package:akwaba_mobile/features/voice/presentation/widgets/voice_player_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

class MockAudioPlayerAdapter extends Mock implements AudioPlayerAdapter {}

void main() {
  group('VoicePlayerWidget', () {
    late MockAudioPlayerAdapter adapter;
    late StreamController<Duration> positionController;
    late StreamController<Duration?> durationController;
    late StreamController<PlayerState> playerStateController;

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
      when(() => adapter.dispose()).thenAnswer((_) async {});
    });

    tearDown(() async {
      await positionController.close();
      await durationController.close();
      await playerStateController.close();
    });

    testWidgets('renders 14 bars, formatted duration, and toggles play/pause on tap', (tester) async {
      expect(VoicePlayerWidget.waveHeights.length, 14);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            audioPlayerAdapterProvider.overrideWithValue(adapter),
          ],
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: VoicePlayerWidget(
                  trackId: 'aya',
                  voiceUrl: '/assets/audio/aya.wav',
                  durationSec: 8,
                  label: 'Voix de Aya',
                  lightMode: true,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Voix de Aya • 0:08'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

      await tester.tap(find.byKey(const Key('voice_play_button_aya')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      verify(
        () => adapter.setUrl(
          'https://akwaba-api-oc6l.onrender.com/assets/audio/aya.wav',
        ),
      ).called(1);
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    });

    testWidgets('renders dark overlay mode cleanly on 320px viewport without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            audioPlayerAdapterProvider.overrideWithValue(adapter),
          ],
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(
              backgroundColor: AkwabaColors.ink,
              body: Padding(
                padding: EdgeInsets.all(12),
                child: VoicePlayerWidget(
                  trackId: 'kouame_long',
                  voiceUrl: '/assets/audio/koffi.wav',
                  durationSec: 64,
                  label: 'Note vocale très longue pour test 320px',
                  lightMode: false,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(
        find.text('Note vocale très longue pour test 320px • 1:04'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
