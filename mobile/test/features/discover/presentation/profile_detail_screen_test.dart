import 'dart:async';

import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/discover/discover.dart';
import 'package:akwaba_mobile/features/safety/data/safety_repository.dart';
import 'package:akwaba_mobile/features/voice/application/voice_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../discover_fixtures.dart';

class _MockDiscoverRepo extends Mock implements DiscoverRepository {}

class _MockSafetyRepo extends Mock implements SafetyRepository {}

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
    GoogleFonts.config.allowRuntimeFetching = false;
    registerFallbackValue(const DiscoverFilters.initial());
    registerFallbackValue(Duration.zero);
  });

  group('ProfileDetailScreen', () {
    late _MockDiscoverRepo discoverRepo;
    late _MockSafetyRepo safetyRepo;
    late _MockAudioAdapter audioAdapter;
    late StreamController<Duration> positionController;
    late StreamController<Duration?> durationController;
    late StreamController<PlayerState> playerStateController;

    setUp(() {
      discoverRepo = _MockDiscoverRepo();
      safetyRepo = _MockSafetyRepo();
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
      when(() => audioAdapter.stop()).thenAnswer((_) async {});
      when(() => audioAdapter.dispose()).thenAnswer((_) async {});
    });

    tearDown(() async {
      await positionController.close();
      await durationController.close();
      await playerStateController.close();
    });

    Widget buildScreen({
      required String profileId,
      void Function(String profileId)? onProfileBlocked,
      VoidCallback? onInsufficientCauris,
    }) {
      final authState = AuthState(
        status: AuthStatus.authenticated,
        user: buildKouameUser(),
        meta: const AppMeta.fallback(),
        publicConfig: demoEnabledConfig,
      );

      return ProviderScope(
        overrides: [
          discoverRepositoryProvider.overrideWithValue(discoverRepo),
          safetyRepositoryProvider.overrideWithValue(safetyRepo),
          audioPlayerAdapterProvider.overrideWithValue(audioAdapter),
          discoverControllerProvider.overrideWith(
            () => DiscoverController(autoLoad: false),
          ),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(authState),
          ),
        ],
        child: MaterialApp(
          theme: AkwabaTheme.light(useGoogleFonts: false),
          home: ProfileDetailScreen(
            profileId: profileId,
            onProfileBlocked: onProfileBlocked,
            onInsufficientCauris: onInsufficientCauris,
          ),
        ),
      );
    }

    testWidgets('renders full profile detail on 320x640 without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final aya = buildAyaProfile(
        passportActive: true,
        passportTargetCity: 'Paris',
      );
      when(() => discoverRepo.fetchProfileDetail('usr_aya')).thenAnswer(
        (_) async => ProfileDetailResult(
          profile: aya,
          compatibility: aya.compatibility,
        ),
      );

      await tester.pumpWidget(buildScreen(profileId: 'usr_aya'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Aya, 26'), findsNWidgets(2));
      expect(find.text('Passeport vers Paris'), findsOneWidget);
      expect(find.text('Pourquoi vous matchez (94%)'), findsOneWidget);
      expect(find.byKey(const Key('voice_play_button_usr_aya')), findsOneWidget);
    });

    testWidgets('shows graceful 404 state for PROFILE_NOT_FOUND', (tester) async {
      when(() => discoverRepo.fetchProfileDetail('usr_missing')).thenThrow(
        const ApiException(
          statusCode: 404,
          code: 'PROFILE_NOT_FOUND',
          message: 'Profil introuvable.',
        ),
      );

      await tester.pumpWidget(buildScreen(profileId: 'usr_missing'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Profil introuvable.'), findsOneWidget);
    });

    testWidgets('invokes onInsufficientCauris on 402 and onProfileBlocked on safety block', (tester) async {
      final aya = buildAyaProfile();
      when(() => discoverRepo.fetchProfileDetail('usr_aya')).thenAnswer(
        (_) async => ProfileDetailResult(profile: aya),
      );
      when(
        () => discoverRepo.swipe(
          targetId: 'usr_aya',
          action: 'super_like',
          reactionNote: any(named: 'reactionNote'),
        ),
      ).thenThrow(
        const ApiException(
          statusCode: 402,
          code: 'INSUFFICIENT_CAURIS',
          message: '60 Cauris requis.',
        ),
      );
      when(
        () => safetyRepo.blockUser(
          targetId: 'usr_aya',
          reason: any(named: 'reason'),
        ),
      ).thenAnswer((_) async {});

      var insufficientCalled = false;
      String? blockedId;
      await tester.pumpWidget(
        buildScreen(
          profileId: 'usr_aya',
          onInsufficientCauris: () => insufficientCalled = true,
          onProfileBlocked: (id) => blockedId = id,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.ensureVisible(find.byKey(const Key('detail_super_button')));
      await tester.tap(find.byKey(const Key('detail_super_button')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(insufficientCalled, isTrue);

      await tester.tap(find.byKey(const Key('profile_detail_safety_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.ensureVisible(
        find.byKey(const Key('safety_sheet_block_only_button')),
      );
      await tester.tap(find.byKey(const Key('safety_sheet_block_only_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(blockedId, 'usr_aya');
    });
  });
}
