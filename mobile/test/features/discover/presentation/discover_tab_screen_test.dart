import 'dart:async';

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

  group('DiscoverTabScreen', () {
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

    Widget buildApp({
      UserSelf? user,
      void Function(String matchId)? onOpenChat,
      void Function(PublicProfile profile, String? presetText)? onOpenDirectDm,
      VoidCallback? onInsufficientCauris,
      VoidCallback? onOpenPassport,
    }) {
      final authState = AuthState(
        status: AuthStatus.authenticated,
        user: user ??
            buildKouameUser(
              passportActive: true,
              passportTargetCity: 'Grand-Bassam',
            ).copyWith(
              passportArrivalDate: '2026-12-20',
              passportDepartureDate: '2027-01-10',
            ),
        meta: const AppMeta.fallback(),
        publicConfig: demoEnabledConfig,
      );

      return ProviderScope(
        overrides: [
          discoverRepositoryProvider.overrideWithValue(discoverRepo),
          safetyRepositoryProvider.overrideWithValue(safetyRepo),
          audioPlayerAdapterProvider.overrideWithValue(audioAdapter),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(authState),
          ),
        ],
        child: MaterialApp(
          theme: AkwabaTheme.light(useGoogleFonts: false),
          home: Scaffold(
            body: DiscoverTabScreen(
              onOpenChat: onOpenChat,
              onOpenDirectDm: onOpenDirectDm,
              onInsufficientCauris: onInsufficientCauris,
              onOpenPassport: onOpenPassport,
            ),
          ),
        ),
      );
    }

    testWidgets(
      'renders cleanly on 320x640 viewport without overflow and displays Vrai Babi & Passeport Babi',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final aya = buildAyaProfile();
        when(() => discoverRepo.fetchDiscover(any()))
            .thenAnswer((_) async => <PublicProfile>[aya]);

        var passportTapped = false;
        PublicProfile? dmTarget;
        String? dmPreset;

        await tester.pumpWidget(
          buildApp(
            onOpenPassport: () => passportTapped = true,
            onOpenDirectDm: (profile, preset) {
              dmTarget = profile;
              dmPreset = preset;
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        expect(find.text('Filtres 225 & Diaspora'), findsOneWidget);
        expect(find.text('1 profils compatibles'), findsOneWidget);
        expect(
          find.text('Actif vers Grand-Bassam (2026-12-20 → 2027-01-10)'),
          findsOneWidget,
        );
        expect(find.text('Aya, 26'), findsOneWidget);
        expect(find.text('94% Alchimie'), findsOneWidget);
        expect(find.text('Pourquoi vous matchez (94%)'), findsOneWidget);
        expect(find.text('30/30'), findsOneWidget);
        expect(find.text('26/32'), findsOneWidget);
        expect(find.text('12/12'), findsOneWidget);
        expect(find.text('8/8'), findsOneWidget);

        await tester.tap(find.byKey(const Key('discover_open_passport_button')));
        await tester.pump();
        expect(passportTapped, isTrue);

        await tester.ensureVisible(find.byKey(const Key('insights_quick_dm_1')));
        await tester.tap(find.byKey(const Key('insights_quick_dm_1')));
        await tester.pump();
        expect(dmTarget?.id, 'usr_aya');
        expect(dmPreset, contains('Aya'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Coup de Foudre Vocal masks portrait until >= 1.5s playback then reveals',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final aya = buildAyaProfile(voiceNoteUrl: '/assets/audio/aya-voice.wav');
        final grace = buildAyaProfile(
          id: 'usr_grace',
          name: 'Grâce',
          voiceNoteUrl: '',
        );
        when(() => discoverRepo.fetchDiscover(any()))
            .thenAnswer((_) async => <PublicProfile>[aya, grace]);

        await tester.pumpWidget(buildApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Toggle Coup de Foudre Vocal ON
        await tester.tap(find.byKey(const Key('toggle_voice_first_switch')));
        await tester.pump();

        expect(find.byKey(const Key('voice_mystery_pill')), findsOneWidget);
        expect(
          find.text('Coup de Foudre Vocal : écoutez 1,5 s pour révéler la photo'),
          findsOneWidget,
        );

        // Tap voice play button and emit 1.5s position
        await tester.ensureVisible(
          find.byKey(const Key('voice_play_button_usr_aya')),
        );
        await tester.tap(find.byKey(const Key('voice_play_button_usr_aya')));
        await tester.pump();

        positionController.add(const Duration(milliseconds: 1600));
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byKey(const Key('voice_mystery_pill')), findsNothing);
        expect(
          find.text('Portrait révélé après écoute vocale !'),
          findsOneWidget,
        );

        // Swipe Aya -> Grâce (no voiceNoteUrl) stays unmasked even with toggle ON
        when(
          () => discoverRepo.swipe(
            targetId: 'usr_aya',
            action: 'pass',
            reactionNote: any(named: 'reactionNote'),
          ),
        ).thenAnswer(
          (_) async => const SwipeResult(action: 'pass', isMatch: false),
        );
        await tester.ensureVisible(find.byKey(const Key('btn_swipe_pass')));
        await tester.tap(find.byKey(const Key('btn_swipe_pass')));
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Grâce, 26'), findsOneWidget);
        expect(find.byKey(const Key('voice_mystery_pill')), findsNothing);
      },
    );

    testWidgets(
      'Contextual reaction modal sends reactionNote, opens Match dialog, and calls onOpenChat',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final aya = buildAyaProfile();
        when(() => discoverRepo.fetchDiscover(any()))
            .thenAnswer((_) async => <PublicProfile>[aya]);
        when(
          () => discoverRepo.swipe(
            targetId: 'usr_aya',
            action: 'like',
            reactionNote: any(named: 'reactionNote'),
          ),
        ).thenAnswer(
          (_) async => SwipeResult(
            action: 'like',
            isMatch: true,
            match: MatchModel.fromJson(swipeMatchSnakeCaseJson(score: 94)),
            caurisBalance: 350,
          ),
        );

        String? openedMatchId;
        await tester.pumpWidget(
          buildApp(onOpenChat: (id) => openedMatchId = id),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await tester.ensureVisible(
          find.byKey(const Key('insights_react_secret_button')),
        );
        await tester.tap(find.byKey(const Key('insights_react_secret_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          find.text('Réaction contextuelle • Gratuite avec un Like'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('reaction_note_input')),
          'Moi aussi fan d’attiéké !',
        );
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('reaction_submit_button')),
        );
        await tester.tap(find.byKey(const Key('reaction_submit_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        verify(
          () => discoverRepo.swipe(
            targetId: 'usr_aya',
            action: 'like',
            reactionNote: 'Moi aussi fan d’attiéké !',
          ),
        ).called(1);

        expect(find.text('Akwaba, c\'est un Match !'), findsOneWidget);
        await tester.tap(find.byKey(const Key('match_modal_open_chat_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(openedMatchId, 'match_kouame_aya');
        // Empty deck state after swiping last card
        expect(
          find.text('Vous avez fait le tour de cette sélection'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('discover_reexplore_button')));
        await tester.pump(const Duration(milliseconds: 50));
        verify(
          () => discoverRepo.fetchDiscover(
            any(
              that: isA<DiscoverFilters>().having(
                (f) => f.includeSwiped,
                'includeSwiped',
                isTrue,
              ),
            ),
          ),
        ).called(1);
      },
    );

    testWidgets('Rewind & Safety report/block work from DiscoverTabScreen', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final aya = buildAyaProfile(id: 'usr_aya', name: 'Aya');
      final sarah = buildAyaProfile(id: 'usr_sarah', name: 'Sarah');
      when(() => discoverRepo.fetchDiscover(any()))
          .thenAnswer((_) async => <PublicProfile>[aya]);
      when(() => discoverRepo.rewindLastPass()).thenAnswer(
        (_) async => RewindResult(restoredProfile: sarah, caurisBalance: 290),
      );
      when(
        () => safetyRepo.blockUser(
          targetId: 'usr_sarah',
          reason: any(named: 'reason'),
        ),
      ).thenAnswer((_) async {});

      await tester.pumpWidget(buildApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(const Key('discover_rewind_button')));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Sarah, 26'), findsOneWidget);
      expect(find.text('Sarah restauré(e) dans le deck.'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('discover_safety_usr_sarah')),
      );
      await tester.tap(find.byKey(const Key('discover_safety_usr_sarah')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.ensureVisible(
        find.byKey(const Key('safety_sheet_block_only_button')),
      );
      await tester.tap(
        find.byKey(const Key('safety_sheet_block_only_button')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Aya, 26'), findsOneWidget);
    });

    testWidgets(
      '320x640 with Coup de Foudre Vocal ON renders without overflow and Filters sheet applies/resets filters',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final aya = buildAyaProfile(
          passportActive: true,
          passportTargetCity: 'Paris',
        );
        when(() => discoverRepo.fetchDiscover(any()))
            .thenAnswer((_) async => <PublicProfile>[aya]);

        await tester.pumpWidget(buildApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Toggle Coup de Foudre Vocal ON at 320x640
        await tester.ensureVisible(
          find.byKey(const Key('toggle_voice_first_switch')),
        );
        await tester.tap(find.byKey(const Key('toggle_voice_first_switch')));
        await tester.pump();
        expect(find.byKey(const Key('voice_mystery_pill')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Open Filters sheet, toggle switches, apply, then reset via "Tout voir"
        await tester.ensureVisible(
          find.byKey(const Key('discover_open_filters_button')),
        );
        await tester.tap(find.byKey(const Key('discover_open_filters_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        await tester.ensureVisible(
          find.byKey(const Key('filter_verified_switch')),
        );
        await tester.tap(find.byKey(const Key('filter_verified_switch')));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('filter_online_switch')),
        );
        await tester.tap(find.byKey(const Key('filter_online_switch')));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('filters_apply_button')),
        );
        await tester.tap(find.byKey(const Key('filters_apply_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        verify(
          () => discoverRepo.fetchDiscover(
            any(
              that: isA<DiscoverFilters>()
                  .having((f) => f.verifiedOnly, 'verifiedOnly', isTrue)
                  .having((f) => f.onlineOnly, 'onlineOnly', isTrue),
            ),
          ),
        ).called(1);

        expect(
          find.text('Filtres 225 & Diaspora • Actifs'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('discover_reset_filters_button')));
        await tester.pump(const Duration(milliseconds: 50));
        verify(
          () => discoverRepo.fetchDiscover(
            any(
              that: isA<DiscoverFilters>()
                  .having((f) => f.verifiedOnly, 'verifiedOnly', isFalse)
                  .having((f) => f.onlineOnly, 'onlineOnly', isFalse)
                  .having((f) => f.includeSwiped, 'includeSwiped', isTrue),
            ),
          ),
        ).called(1);
      },
    );
  });
}
