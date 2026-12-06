import 'dart:async';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/payments/application/wallet_controller.dart';
import 'package:akwaba_mobile/features/payments/data/iap_billing_adapter.dart';
import 'package:akwaba_mobile/features/payments/data/payment_models.dart';
import 'package:akwaba_mobile/features/payments/data/wallet_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../payment_fixtures.dart';

class MockWalletRepository extends Mock implements WalletRepository {}

class MockDigitalStoreBillingPort extends Mock
    implements DigitalStoreBillingPort {}

class MockRealtimeSocket extends Mock implements RealtimeSocket {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockAkwabaApiClient extends Mock implements AkwabaApiClient {}

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initialState) : super(autoBootstrap: false);

  final AuthState _initialState;
  int refreshMeCalls = 0;

  @override
  AuthState build() => _initialState;

  @override
  Future<void> refreshMe() async {
    refreshMeCalls++;
  }
}

void main() {
  group('WalletController (Riverpod 3 Notifier)', () {
    late MockWalletRepository walletRepo;
    late MockDigitalStoreBillingPort billingPort;
    late MockRealtimeSocket socket;
    late StreamController<WsEvent> wsController;
    late StreamController<StorePurchaseUpdate> iapController;

    setUp(() {
      walletRepo = MockWalletRepository();
      billingPort = MockDigitalStoreBillingPort();
      socket = MockRealtimeSocket();
      wsController = StreamController<WsEvent>.broadcast();
      iapController = StreamController<StorePurchaseUpdate>.broadcast();

      when(() => socket.events).thenAnswer((_) => wsController.stream);
      when(() => billingPort.updates).thenAnswer((_) => iapController.stream);
      when(() => billingPort.getCapabilities()).thenAnswer(
        (_) async => const StoreBillingCapabilities(
          storeAvailable: false,
          platformLabel: 'Google Play Billing',
          receiptVerificationConfigured: false,
          statusMessage: 'Mode abstraction locale',
          configuredSkus: IapBillingAdapter.defaultAkwabaSkus,
        ),
      );
      when(() => walletRepo.getCatalog())
          .thenAnswer((_) async => buildSampleCatalog());
      when(() => walletRepo.getWallet())
          .thenAnswer((_) async => buildSampleWallet(caurisBalance: 350));
    });

    tearDown(() async {
      await wsController.close();
      await iapController.close();
    });

    ProviderContainer createContainer({
      _FakeAuthController? authFake,
      bool autoLoad = false,
    }) {
      final initialAuth = AuthState(
        status: AuthStatus.authenticated,
        user: buildKouameUser(caurisBalance: 350),
        publicConfig: demoEnabledConfig,
      );
      return ProviderContainer(
        overrides: [
          walletRepositoryProvider.overrideWithValue(walletRepo),
          digitalStoreBillingProvider.overrideWithValue(billingPort),
          realtimeSocketProvider.overrideWithValue(socket),
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          apiClientProvider.overrideWithValue(MockAkwabaApiClient()),
          authControllerProvider.overrideWith(
            () => authFake ?? _FakeAuthController(initialAuth),
          ),
          walletControllerProvider.overrideWith(
            () => WalletController(
              autoLoad: autoLoad,
              utcClock: () => DateTime.utc(2026, 11, 28, 12),
            ),
          ),
        ],
      );
    }

    test('loadAll fetches catalog, wallet, IAP readiness, and syncs AuthController user', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(walletControllerProvider.notifier).loadAll();
      final state = container.read(walletControllerProvider);

      expect(state.isLoading, isFalse);
      expect(state.catalog?.subscriptions, hasLength(3));
      expect(state.wallet?.transactions, hasLength(2));
      expect(state.selectedMethodCode, 'wave');
      expect(state.iapCapabilities?.configuredSkus, hasLength(6));
      expect(container.read(authControllerProvider).user?.caurisBalance, 350);
    });

    test('claimDailyCheckin updates balance & streak on 200 and handles E8 alreadyClaimed without errorMessage', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(walletControllerProvider.notifier).loadAll();

      when(() => walletRepo.claimDailyCheckin()).thenAnswer(
        (_) async => const DailyCheckinResult(
          ok: true,
          alreadyClaimed: false,
          reward: 15,
          streak: 1,
          balance: 365,
          message: '+15 Cauris offerts (Série : 1 jour) !',
        ),
      );
      when(() => walletRepo.getWallet()).thenAnswer(
        (_) async => buildSampleWallet(
          caurisBalance: 365,
          checkinStreak: 1,
          lastCheckinDate: '2026-11-28',
        ),
      );

      await container.read(walletControllerProvider.notifier).claimDailyCheckin();
      var state = container.read(walletControllerProvider);
      expect(state.checkinSuccess, isTrue);
      expect(state.alreadyClaimedToday, isTrue);
      expect(state.errorMessage, isNull);
      expect(container.read(authControllerProvider).user?.caurisBalance, 365);
      expect(container.read(authControllerProvider).user?.checkinStreak, 1);

      // E8: already claimed response must set friendly notice and clear errorMessage
      when(() => walletRepo.claimDailyCheckin()).thenAnswer(
        (_) async => const DailyCheckinResult(
          ok: false,
          alreadyClaimed: true,
          reward: 0,
          streak: 1,
          balance: 365,
          message: 'Bonus du jour déjà réclamé ! Reviens demain.',
        ),
      );

      await container.read(walletControllerProvider.notifier).claimDailyCheckin();
      state = container.read(walletControllerProvider);
      expect(state.checkinSuccess, isFalse);
      expect(state.checkinNotice, contains('déjà réclamé'));
      expect(state.errorMessage, isNull);
    });

    test('claimDailyCheckin preserves existing caurisBalance and streak when E8 400 omits them', () async {
      when(() => walletRepo.getWallet()).thenAnswer(
        (_) async => buildSampleWallet(caurisBalance: 500, checkinStreak: 3),
      );
      final authFake = _FakeAuthController(
        AuthState(
          status: AuthStatus.authenticated,
          user: buildKouameUser(caurisBalance: 500),
          publicConfig: demoEnabledConfig,
        ),
      );
      final container = createContainer(authFake: authFake);
      addTearDown(container.dispose);

      await container.read(walletControllerProvider.notifier).loadAll();
      expect(container.read(authControllerProvider).user?.caurisBalance, 500);
      expect(container.read(authControllerProvider).user?.checkinStreak, 3);

      const omittedE8 = ApiException(
        statusCode: 400,
        code: 'ALREADY_CLAIMED',
        message: 'Bonus du jour déjà réclamé ! Reviens demain.',
        rawData: <String, dynamic>{
          'ok': false,
          'alreadyClaimed': true,
          'message': 'Bonus du jour déjà réclamé ! Reviens demain.',
        },
      );
      when(() => walletRepo.claimDailyCheckin()).thenAnswer(
        (_) async => DailyCheckinResult.fromAlreadyClaimedException(omittedE8),
      );

      final result = await container
          .read(walletControllerProvider.notifier)
          .claimDailyCheckin();

      expect(result?.alreadyClaimed, isTrue);
      expect(container.read(authControllerProvider).user?.caurisBalance, 500);
      expect(container.read(authControllerProvider).user?.checkinStreak, 3);
      expect(
        container.read(walletControllerProvider).wallet?.user.caurisBalance,
        500,
      );
      expect(
        container.read(walletControllerProvider).wallet?.user.checkinStreak,
        3,
      );
    });

    test('WsPaymentCompleted refreshes wallet and AuthController.refreshMe', () async {
      final authFake = _FakeAuthController(
        AuthState(
          status: AuthStatus.authenticated,
          user: buildKouameUser(caurisBalance: 350),
          publicConfig: demoEnabledConfig,
        ),
      );
      final container = createContainer(authFake: authFake);
      addTearDown(container.dispose);

      await container.read(walletControllerProvider.notifier).loadAll();

      when(() => walletRepo.getWallet()).thenAnswer(
        (_) async => buildSampleWallet(
          caurisBalance: 850,
          subscriptionTier: 'babi_gold',
        ),
      );

      wsController.add(
        const WsPaymentCompleted(
          reference: 'MTX-WS-99',
          grantedSummary: 'Pass Babi Gold • 1 Mois activé + 500 Cauris',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final state = container.read(walletControllerProvider);
      expect(state.lastCompletedReference, 'MTX-WS-99');
      expect(state.lastGrantedSummary, contains('Pass Babi Gold'));
      expect(authFake.refreshMeCalls, 1);
      expect(container.read(authControllerProvider).user?.caurisBalance, 850);
    });

    test('IAP purchase & restore update iapStatusMessage from stream', () async {
      when(
        () => billingPort.purchaseProduct(
          'cauris_250',
          applicationUserName: 'usr_kouame',
        ),
      ).thenAnswer((_) async => true);
      when(
        () => billingPort.restorePurchases(applicationUserName: 'usr_kouame'),
      ).thenAnswer((_) async {});

      final container = createContainer();
      addTearDown(container.dispose);
      await container.read(walletControllerProvider.notifier).loadAll();

      final started = await container
          .read(walletControllerProvider.notifier)
          .purchaseViaStore('cauris_250');
      expect(started, isTrue);

      iapController.add(
        const StorePurchaseUpdate(
          sku: 'cauris_250',
          status: StorePurchaseStatus.purchased,
          verificationPayload: 'token',
          pendingCompletePurchase: false,
          syncResult: IapSyncResult(
            synced: false,
            backendConfigured: false,
            message: 'Reçu Store capturé localement.',
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(walletControllerProvider).iapStatusMessage,
        'Reçu Store capturé localement.',
      );

      await container
          .read(walletControllerProvider.notifier)
          .restoreStorePurchases();
      verify(
        () => billingPort.restorePurchases(applicationUserName: 'usr_kouame'),
      ).called(1);
    });
  });
}
