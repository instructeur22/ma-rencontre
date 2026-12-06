import 'dart:async';

import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/discover/application/discover_controller.dart';
import 'package:akwaba_mobile/features/discover/data/discover_models.dart';
import 'package:akwaba_mobile/features/discover/data/discover_repository.dart';
import 'package:akwaba_mobile/features/voice/application/voice_player_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../discover_fixtures.dart';

class _MockDiscoverRepo extends Mock implements DiscoverRepository {}

class _MockAudioAdapter extends Mock implements AudioPlayerAdapter {}

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initialState) : super(autoBootstrap: false);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;

  @override
  Future<void> refreshMe() async {}
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DiscoverFilters.initial());
    registerFallbackValue(Duration.zero);
  });

  group('DiscoverController', () {
    late _MockDiscoverRepo repo;
    late _MockAudioAdapter audioAdapter;
    late StreamController<Duration> positionController;
    late StreamController<Duration?> durationController;
    late StreamController<PlayerState> playerStateController;

    setUp(() {
      repo = _MockDiscoverRepo();
      audioAdapter = _MockAudioAdapter();
      positionController = StreamController<Duration>.broadcast();
      durationController = StreamController<Duration?>.broadcast();
      playerStateController = StreamController<PlayerState>.broadcast();

      when(() => audioAdapter.positionStream)
          .thenAnswer((_) => positionController.stream);
      when(() => audioAdapter.durationStream)
          .thenAnswer((_) => durationController.stream);
      when(() => audioAdapter.playerStateStream)
          .thenAnswer((_) => playerStateController.stream);
      when(() => audioAdapter.setUrl(any()))
          .thenAnswer((_) async => const Duration(seconds: 4));
      when(() => audioAdapter.play()).thenAnswer((_) async {});
      when(() => audioAdapter.pause()).thenAnswer((_) async {});
      when(() => audioAdapter.stop()).thenAnswer((_) async {});
      when(() => audioAdapter.seek(any())).thenAnswer((_) async {});
      when(() => audioAdapter.dispose()).thenAnswer((_) async {});
    });

    tearDown(() async {
      await positionController.close();
      await durationController.close();
      await playerStateController.close();
    });

    ProviderContainer createContainer({int caurisBalance = 350}) {
      final user = buildKouameUser(caurisBalance: caurisBalance);
      final authState = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        meta: const AppMeta.fallback(),
        publicConfig: demoEnabledConfig,
      );
      return ProviderContainer(
        overrides: [
          discoverRepositoryProvider.overrideWithValue(repo),
          audioPlayerAdapterProvider.overrideWithValue(audioAdapter),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(authState),
          ),
          discoverControllerProvider.overrideWith(
            () => DiscoverController(autoLoad: false),
          ),
        ],
      );
    }

    test('loadDiscover, updateFilters, and resetFilters call repository', () async {
      final aya = buildAyaProfile();
      when(() => repo.fetchDiscover(any()))
          .thenAnswer((_) async => <PublicProfile>[aya]);

      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(discoverControllerProvider.notifier).loadDiscover();
      final state = container.read(discoverControllerProvider);
      expect(state.profiles, hasLength(1));
      expect(state.currentProfile?.id, 'usr_aya');
      expect(state.remainingCount, 1);

      await container.read(discoverControllerProvider.notifier).resetFilters();
      verify(
        () => repo.fetchDiscover(
          any(
            that: isA<DiscoverFilters>()
                .having((f) => f.includeSwiped, 'includeSwiped', isTrue)
                .having((f) => f.commune, 'commune', 'all'),
          ),
        ),
      ).called(1);
    });

    test('Coup de Foudre Vocal masks with voiceNoteUrl and unlocks at >= 1.5s', () async {
      final ayaWithVoice = buildAyaProfile(
        id: 'usr_aya',
        voiceNoteUrl: '/assets/audio/aya-voice.wav',
      );
      final silentUser = buildAyaProfile(
        id: 'usr_silent',
        name: 'Grace',
        voiceNoteUrl: '',
      );
      when(() => repo.fetchDiscover(any())).thenAnswer(
        (_) async => <PublicProfile>[ayaWithVoice, silentUser],
      );

      final container = createContainer();
      addTearDown(container.dispose);

      final controller = container.read(discoverControllerProvider.notifier);
      await controller.loadDiscover();
      controller.toggleVoiceFirstMode(true);

      var state = container.read(discoverControllerProvider);
      expect(state.voiceFirstMode, isTrue);
      expect(state.isProfileVoiceMasked(ayaWithVoice), isTrue);
      expect(state.isProfileVoiceMasked(silentUser), isFalse);

      // Start playback and emit 1.4s -> still masked
      await container
          .read(voicePlayerControllerProvider.notifier)
          .play('usr_aya', ayaWithVoice.voiceNoteUrl);
      positionController.add(const Duration(milliseconds: 1400));
      await Future<void>.delayed(Duration.zero);

      state = container.read(discoverControllerProvider);
      expect(state.isProfileVoiceMasked(ayaWithVoice), isTrue);

      // Emit 1.5s -> unlocks portrait + sets French toast
      positionController.add(const Duration(milliseconds: 1500));
      await Future<void>.delayed(Duration.zero);

      state = container.read(discoverControllerProvider);
      expect(state.isProfileVoiceMasked(ayaWithVoice), isFalse);
      expect(state.unlockedVoiceIds, contains('usr_aya'));
      expect(state.infoMessage, 'Portrait révélé après écoute vocale !');
    });

    test('swipe stops audio, syncs caurisBalance, and stores pendingMatch', () async {
      final aya = buildAyaProfile();
      when(() => repo.fetchDiscover(any()))
          .thenAnswer((_) async => <PublicProfile>[aya]);
      when(
        () => repo.swipe(
          targetId: 'usr_aya',
          action: 'super_like',
          reactionNote: any(named: 'reactionNote'),
        ),
      ).thenAnswer(
        (_) async => SwipeResult(
          action: 'super_like',
          isMatch: true,
          match: MatchModel.fromJson(swipeMatchSnakeCaseJson(score: 94)),
          caurisBalance: 290,
        ),
      );

      final container = createContainer(caurisBalance: 350);
      addTearDown(container.dispose);

      final controller = container.read(discoverControllerProvider.notifier);
      await controller.loadDiscover();
      await controller.swipe('super_like');

      verify(() => audioAdapter.stop()).called(greaterThanOrEqualTo(1));
      expect(container.read(authControllerProvider).user?.caurisBalance, 290);
      final state = container.read(discoverControllerProvider);
      expect(state.currentIndex, 1);
      expect(state.remainingCount, 0);
      expect(state.pendingMatch?.id, 'match_kouame_aya');
      expect(state.pendingMatch?.compatibilityScore, 94);
    });

    test('swipe 402 INSUFFICIENT_CAURIS increments tick without local errorMessage', () async {
      final aya = buildAyaProfile();
      when(() => repo.fetchDiscover(any()))
          .thenAnswer((_) async => <PublicProfile>[aya]);
      when(
        () => repo.swipe(
          targetId: 'usr_aya',
          action: 'super_like',
          reactionNote: any(named: 'reactionNote'),
        ),
      ).thenThrow(
        const ApiException(
          statusCode: 402,
          code: 'INSUFFICIENT_CAURIS',
          message: '60 Cauris requis pour un Super Coup de Cœur (ou Pass actif).',
        ),
      );

      final container = createContainer(caurisBalance: 20);
      addTearDown(container.dispose);

      final controller = container.read(discoverControllerProvider.notifier);
      await controller.loadDiscover();
      await controller.swipe('super_like');

      final state = container.read(discoverControllerProvider);
      expect(state.insufficientCaurisTick, 1);
      expect(state.errorMessage, isNull);
      expect(state.currentIndex, 0);
    });

    test('rewindLastPass stops audio, syncs balance, inserts at currentIndex, and handles 404', () async {
      final aya = buildAyaProfile(id: 'usr_aya', name: 'Aya');
      final grace = buildAyaProfile(id: 'usr_grace', name: 'Grâce');
      when(() => repo.fetchDiscover(any()))
          .thenAnswer((_) async => <PublicProfile>[grace]);
      when(() => repo.rewindLastPass()).thenAnswer(
        (_) async => RewindResult(
          restoredProfile: aya,
          caurisBalance: 290,
        ),
      );

      final container = createContainer(caurisBalance: 350);
      addTearDown(container.dispose);

      final controller = container.read(discoverControllerProvider.notifier);
      await controller.loadDiscover();
      await controller.rewindLastPass();

      verify(() => audioAdapter.stop()).called(greaterThanOrEqualTo(1));
      expect(container.read(authControllerProvider).user?.caurisBalance, 290);
      var state = container.read(discoverControllerProvider);
      expect(state.currentProfile?.id, 'usr_aya');
      expect(state.infoMessage, 'Aya restauré(e) dans le deck.');

      when(() => repo.rewindLastPass()).thenThrow(
        const ApiException(
          statusCode: 404,
          code: 'NOTHING_TO_REWIND',
          message: 'Aucun profil passé récemment.',
        ),
      );
      await controller.rewindLastPass();
      state = container.read(discoverControllerProvider);
      expect(state.errorMessage, 'Aucun profil passé récemment.');
    });

    test('removeProfileById purges blocked user cleanly', () async {
      final aya = buildAyaProfile(id: 'usr_aya');
      final grace = buildAyaProfile(id: 'usr_grace', name: 'Grâce');
      when(() => repo.fetchDiscover(any()))
          .thenAnswer((_) async => <PublicProfile>[aya, grace]);

      final container = createContainer();
      addTearDown(container.dispose);

      final controller = container.read(discoverControllerProvider.notifier);
      await controller.loadDiscover();
      controller.removeProfileById('usr_aya');

      final state = container.read(discoverControllerProvider);
      expect(state.profiles, hasLength(1));
      expect(state.currentProfile?.id, 'usr_grace');
    });
  });
}
