import 'dart:async';

import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/discover/data/discover_models.dart';
import 'package:akwaba_mobile/features/discover/data/discover_repository.dart';
import 'package:akwaba_mobile/features/likes/likes.dart';
import 'package:akwaba_mobile/features/safety/data/safety_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../../discover/discover_fixtures.dart';

class _MockLikesRepo extends Mock implements LikesRepository {}

class _MockDiscoverRepo extends Mock implements DiscoverRepository {}

class _MockSafetyRepo extends Mock implements SafetyRepository {}

class _MockRealtimeSocket extends Mock implements RealtimeSocket {}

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
  });

  group('LikesTabScreen', () {
    late _MockLikesRepo likesRepo;
    late _MockDiscoverRepo discoverRepo;
    late _MockSafetyRepo safetyRepo;
    late _MockRealtimeSocket socket;
    late StreamController<WsEvent> wsController;

    setUp(() {
      likesRepo = _MockLikesRepo();
      discoverRepo = _MockDiscoverRepo();
      safetyRepo = _MockSafetyRepo();
      socket = _MockRealtimeSocket();
      wsController = StreamController<WsEvent>.broadcast();

      when(() => socket.events).thenAnswer((_) => wsController.stream);
    });

    tearDown(() async {
      await wsController.close();
    });

    Widget buildApp({
      void Function(String matchId)? onOpenChat,
      VoidCallback? onInsufficientCauris,
      VoidCallback? onGoToDiscover,
    }) {
      final authState = AuthState(
        status: AuthStatus.authenticated,
        user: buildKouameUser(caurisBalance: 350),
        meta: const AppMeta.fallback(),
        publicConfig: demoEnabledConfig,
      );

      return ProviderScope(
        overrides: [
          likesRepositoryProvider.overrideWithValue(likesRepo),
          discoverRepositoryProvider.overrideWithValue(discoverRepo),
          safetyRepositoryProvider.overrideWithValue(safetyRepo),
          realtimeSocketProvider.overrideWithValue(socket),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(authState),
          ),
        ],
        child: MaterialApp(
          theme: AkwabaTheme.light(useGoogleFonts: false),
          home: Scaffold(
            body: LikesTabScreen(
              onOpenChat: onOpenChat,
              onInsufficientCauris: onInsufficientCauris,
              onGoToDiscover: onGoToDiscover,
            ),
          ),
        ),
      );
    }

    testWidgets(
      'renders cleanly on 320x640 without overflow and opens chat on match card',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        when(() => likesRepo.fetchMatches())
            .thenAnswer((_) async => <MatchModel>[buildSampleMatch()]);
        when(() => likesRepo.fetchAdmirers()).thenAnswer(
          (_) async => const AdmirersResponse(
            admirers: <AdmirerItem>[],
            isVip: false,
          ),
        );

        String? openedChatId;
        await tester.pumpWidget(
          buildApp(onOpenChat: (id) => openedChatId = id),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        expect(find.text('Admirateurs & Matchs Mutuels'), findsOneWidget);
        expect(
          find.text('La discussion après un match est 100 % gratuite sur AKWABA.'),
          findsOneWidget,
        );
        expect(find.text('Aya, 26'), findsOneWidget);
        expect(find.text('94%'), findsOneWidget);
        expect(find.text('Discuter gratuitement'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('match_open_chat_match_kouame_aya')),
        );
        await tester.tap(
          find.byKey(const Key('match_open_chat_match_kouame_aya')),
        );
        await tester.pump();
        expect(openedChatId, 'match_kouame_aya');
      },
    );

    testWidgets('shows French empty states for both segments', (tester) async {
      when(() => likesRepo.fetchMatches())
          .thenAnswer((_) async => const <MatchModel>[]);
      when(() => likesRepo.fetchAdmirers()).thenAnswer(
        (_) async => const AdmirersResponse(
          admirers: <AdmirerItem>[],
          isVip: false,
        ),
      );

      var goToDiscoverCalled = false;
      await tester.pumpWidget(
        buildApp(onGoToDiscover: () => goToDiscoverCalled = true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.text(
          'Aucun match pour le moment. Explorez le deck pour trouver votre alchimie !',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('likes_go_to_discover_button')));
      await tester.pump();
      expect(goToDiscoverCalled, isTrue);

      await tester.tap(find.byKey(const Key('likes_segment_admirers')));
      await tester.pump();
      expect(
        find.text('Tous vos admirateurs sont déjà dans vos matchs !'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Admirers flow: blurred admirer -> reveal 120 Cauris -> unlocked -> likeBack -> Match modal',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        var admirersCall = 0;
        when(() => likesRepo.fetchMatches()).thenAnswer(
          (_) async => const <MatchModel>[],
        );
        when(() => likesRepo.fetchAdmirers()).thenAnswer((_) async {
          admirersCall++;
          if (admirersCall == 1) {
            return AdmirersResponse(
              admirers: <AdmirerItem>[buildLockedAdmirer()],
              isVip: false,
              revealCostCauris: 120,
            );
          }
          return AdmirersResponse(
            admirers: <AdmirerItem>[buildUnlockedAdmirer()],
            isVip: false,
            revealCostCauris: 120,
          );
        });
        when(() => likesRepo.revealAdmirer('usr_nadia')).thenAnswer(
          (_) async => RevealAdmirerResult(
            profile: buildAyaProfile(id: 'usr_nadia', name: 'Nadia', age: 28),
            caurisBalance: 230,
          ),
        );
        when(
          () => discoverRepo.swipe(
            targetId: 'usr_nadia',
            action: 'like',
            reactionNote: any(named: 'reactionNote'),
          ),
        ).thenAnswer(
          (_) async => SwipeResult(
            action: 'like',
            isMatch: true,
            match: MatchModel.fromJson(
              swipeMatchSnakeCaseJson(matchId: 'match_nadia', score: 89),
            ),
            caurisBalance: 230,
          ),
        );

        String? openedChatId;
        await tester.pumpWidget(
          buildApp(onOpenChat: (id) => openedChatId = id),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.byKey(const Key('likes_segment_admirers')));
        await tester.pump();

        expect(find.text('N•••, 28'), findsOneWidget);
        expect(find.text('Super Cœur ★'), findsOneWidget);
        expect(find.text('Révéler (120 Cauris)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('admirer_reveal_usr_nadia')));
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Admirateur révélé : Nadia !'), findsOneWidget);
        expect(find.text('Nadia, 28'), findsOneWidget);
        expect(find.text('Matcher & discuter'), findsOneWidget);

        await tester.tap(find.byKey(const Key('admirer_like_back_usr_nadia')));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Akwaba, c\'est un Match !'), findsOneWidget);
        await tester.tap(find.byKey(const Key('match_modal_open_chat_button')));
        await tester.pump();

        expect(openedChatId, 'match_nadia');
      },
    );

    testWidgets('402 during reveal invokes onInsufficientCauris without duplicate SnackBar', (tester) async {
      when(() => likesRepo.fetchMatches())
          .thenAnswer((_) async => const <MatchModel>[]);
      when(() => likesRepo.fetchAdmirers()).thenAnswer(
        (_) async => AdmirersResponse(
          admirers: <AdmirerItem>[buildLockedAdmirer()],
          isVip: false,
          revealCostCauris: 120,
        ),
      );
      when(() => likesRepo.revealAdmirer('usr_nadia')).thenThrow(
        const ApiException(
          statusCode: 402,
          code: 'INSUFFICIENT_CAURIS',
          message: '120 Cauris requis pour révéler cet admirateur.',
        ),
      );

      var insufficientCalled = false;
      await tester.pumpWidget(
        buildApp(onInsufficientCauris: () => insufficientCalled = true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(const Key('likes_segment_admirers')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('admirer_reveal_usr_nadia')));
      await tester.pump(const Duration(milliseconds: 50));

      expect(insufficientCalled, isTrue);
      expect(
        find.text('120 Cauris requis pour révéler cet admirateur.'),
        findsNothing,
      );
    });
  });
}
