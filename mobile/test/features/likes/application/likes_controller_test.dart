import 'dart:async';

import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/discover/data/discover_models.dart';
import 'package:akwaba_mobile/features/discover/data/discover_repository.dart';
import 'package:akwaba_mobile/features/likes/application/likes_controller.dart';
import 'package:akwaba_mobile/features/likes/data/likes_models.dart';
import 'package:akwaba_mobile/features/likes/data/likes_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../../discover/discover_fixtures.dart';

class _MockLikesRepo extends Mock implements LikesRepository {}

class _MockDiscoverRepo extends Mock implements DiscoverRepository {}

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
  group('LikesController', () {
    late _MockLikesRepo likesRepo;
    late _MockDiscoverRepo discoverRepo;
    late _MockRealtimeSocket socket;
    late StreamController<WsEvent> wsController;

    setUp(() {
      likesRepo = _MockLikesRepo();
      discoverRepo = _MockDiscoverRepo();
      socket = _MockRealtimeSocket();
      wsController = StreamController<WsEvent>.broadcast();

      when(() => socket.events).thenAnswer((_) => wsController.stream);
    });

    tearDown(() async {
      await wsController.close();
    });

    ProviderContainer createContainer({int caurisBalance = 350}) {
      final authState = AuthState(
        status: AuthStatus.authenticated,
        user: buildKouameUser(caurisBalance: caurisBalance),
        meta: const AppMeta.fallback(),
        publicConfig: demoEnabledConfig,
      );
      return ProviderContainer(
        overrides: [
          likesRepositoryProvider.overrideWithValue(likesRepo),
          discoverRepositoryProvider.overrideWithValue(discoverRepo),
          realtimeSocketProvider.overrideWithValue(socket),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(authState),
          ),
          likesControllerProvider.overrideWith(
            () => LikesController(autoLoad: false),
          ),
        ],
      );
    }

    test('loadAll loads matches and admirers in parallel', () async {
      when(() => likesRepo.fetchMatches())
          .thenAnswer((_) async => <MatchModel>[buildSampleMatch()]);
      when(() => likesRepo.fetchAdmirers()).thenAnswer(
        (_) async => AdmirersResponse(
          admirers: <AdmirerItem>[buildLockedAdmirer()],
          isVip: false,
          revealCostCauris: 120,
        ),
      );

      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(likesControllerProvider.notifier).loadAll();
      final state = container.read(likesControllerProvider);
      expect(state.matches, hasLength(1));
      expect(state.admirers, hasLength(1));
      expect(state.admirers.first.unlocked, isFalse);
      expect(state.revealCostCauris, 120);
    });

    test('revealAdmirer syncs caurisBalance, unlocks item, and handles 402', () async {
      when(() => likesRepo.fetchMatches())
          .thenAnswer((_) async => const <MatchModel>[]);
      when(() => likesRepo.fetchAdmirers()).thenAnswer(
        (_) async => AdmirersResponse(
          admirers: <AdmirerItem>[buildLockedAdmirer()],
          isVip: false,
          revealCostCauris: 120,
        ),
      );
      when(() => likesRepo.revealAdmirer('usr_nadia')).thenAnswer(
        (_) async => RevealAdmirerResult(
          profile: buildAyaProfile(id: 'usr_nadia', name: 'Nadia', age: 28),
          caurisBalance: 230,
        ),
      );

      final container = createContainer(caurisBalance: 350);
      addTearDown(container.dispose);

      final controller = container.read(likesControllerProvider.notifier);
      await controller.loadAll();
      await controller.revealAdmirer('usr_nadia');

      expect(container.read(authControllerProvider).user?.caurisBalance, 230);
      var state = container.read(likesControllerProvider);
      expect(state.admirers.first.unlocked, isTrue);
      expect(state.admirers.first.profile.name, 'Nadia');
      expect(state.infoMessage, 'Admirateur révélé : Nadia !');

      when(() => likesRepo.revealAdmirer('usr_other')).thenThrow(
        const ApiException(
          statusCode: 402,
          code: 'INSUFFICIENT_CAURIS',
          message: '120 Cauris requis pour révéler cet admirateur.',
        ),
      );
      await controller.revealAdmirer('usr_other');
      state = container.read(likesControllerProvider);
      expect(state.insufficientCaurisTick, 1);
      expect(state.errorMessage, isNull);
    });

    test('likeBack matches unlocked admirer, sets pendingMatch, and deduplicates WsMatch toast', () async {
      when(() => likesRepo.fetchMatches())
          .thenAnswer((_) async => const <MatchModel>[]);
      when(() => likesRepo.fetchAdmirers()).thenAnswer(
        (_) async => AdmirersResponse(
          admirers: <AdmirerItem>[buildUnlockedAdmirer()],
          isVip: false,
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

      final container = createContainer(caurisBalance: 230);
      addTearDown(container.dispose);

      final controller = container.read(likesControllerProvider.notifier);
      await controller.loadAll();
      await controller.likeBack('usr_nadia');

      var state = container.read(likesControllerProvider);
      expect(state.pendingMatch?.id, 'match_nadia');
      expect(state.admirers, isEmpty);

      // Same matchId over WS does NOT emit duplicate toast
      wsController.add(
        WsMatch(matchId: 'match_nadia', partner: ayaProfileJson(name: 'Nadia')),
      );
      await Future<void>.delayed(Duration.zero);
      state = container.read(likesControllerProvider);
      expect(state.wsMatchToastTick, 0);

      // Another matchId over WS DOES emit toast
      wsController.add(
        WsMatch(matchId: 'match_sarah', partner: ayaProfileJson(name: 'Sarah')),
      );
      await Future<void>.delayed(Duration.zero);
      state = container.read(likesControllerProvider);
      expect(state.wsMatchToastTick, 1);
      expect(state.wsMatchToast, 'Nouveau match avec Sarah !');
    });

    test('removeUserById removes blocked user from both matches and admirers', () async {
      when(() => likesRepo.fetchMatches())
          .thenAnswer((_) async => <MatchModel>[buildSampleMatch()]);
      when(() => likesRepo.fetchAdmirers()).thenAnswer(
        (_) async => AdmirersResponse(
          admirers: <AdmirerItem>[buildLockedAdmirer(id: 'usr_aya')],
          isVip: false,
        ),
      );

      final container = createContainer();
      addTearDown(container.dispose);

      final controller = container.read(likesControllerProvider.notifier);
      await controller.loadAll();
      controller.removeUserById('usr_aya');

      final state = container.read(likesControllerProvider);
      expect(state.matches, isEmpty);
      expect(state.admirers, isEmpty);
    });
  });
}
