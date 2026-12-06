import 'dart:async';

import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/payments/application/payment_orchestrator.dart';
import 'package:akwaba_mobile/features/payments/data/geniuspay_checkout_launcher.dart';
import 'package:akwaba_mobile/features/payments/data/payment_models.dart';
import 'package:akwaba_mobile/features/payments/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../payment_fixtures.dart';

class MockWalletRepository extends Mock implements WalletRepository {}

class MockRealtimeSocket extends Mock implements RealtimeSocket {}

void main() {
  group('PaymentOrchestrator', () {
    late MockWalletRepository repo;
    late MockRealtimeSocket socket;
    late StreamController<WsEvent> wsController;
    late PublicConfig activeConfig;
    late int updateUserCount;
    late int refreshMeCount;
    late int refreshWalletCount;
    UserSelf? lastUpdatedUser;

    setUp(() {
      repo = MockWalletRepository();
      socket = MockRealtimeSocket();
      wsController = StreamController<WsEvent>.broadcast();
      activeConfig = demoEnabledConfig; // paymentSandboxUi: false
      updateUserCount = 0;
      refreshMeCount = 0;
      refreshWalletCount = 0;
      lastUpdatedUser = null;

      when(() => socket.events).thenAnswer((_) => wsController.stream);
    });

    tearDown(() async {
      await wsController.close();
    });

    PaymentOrchestrator createOrchestrator({
      Duration pollInterval = const Duration(milliseconds: 10),
      int maxPollAttempts = 5,
    }) {
      return PaymentOrchestrator(
        walletRepository: repo,
        checkoutLauncher: GeniusPayCheckoutLauncher(
          geniusPayOpener: (_) async => true,
        ),
        realtimeSocket: socket,
        readPublicConfig: () => activeConfig,
        onUpdateUser: (user) {
          updateUserCount++;
          lastUpdatedUser = user;
        },
        onRefreshMe: () async {
          refreshMeCount++;
        },
        onRefreshWallet: () async {
          refreshWalletCount++;
        },
        pollInterval: pollInterval,
        maxPollAttempts: maxPollAttempts,
      );
    }

    test('awaitCompletion polls pending -> completed and syncs user & wallet once', () async {
      final session = CheckoutSession.fromCheckoutResponse(
        checkoutResponseJson(reference: 'MTX-POLL-1', simulated: false),
      );

      var pollCall = 0;
      when(() => repo.checkPaymentStatus('MTX-POLL-1')).thenAnswer((_) async {
        pollCall++;
        if (pollCall < 2) {
          return PaymentStatusResult.fromJson(
            paymentStatusJson(
              reference: 'MTX-POLL-1',
              status: 'pending',
              fulfilled: 0,
              grantedSummary: '',
            ),
          );
        }
        return PaymentStatusResult.fromJson(
          paymentStatusJson(
            reference: 'MTX-POLL-1',
            status: 'completed',
            fulfilled: 1,
            grantedSummary: 'Pass Babi Gold • 1 Mois activé + 500 Cauris',
          ),
        );
      });

      final orchestrator = createOrchestrator();
      final outcome = await orchestrator.awaitCompletion(session: session);

      expect(outcome.isCompleted, isTrue);
      expect(outcome.grantedSummary, contains('Pass Babi Gold'));
      expect(pollCall, 2);
      expect(updateUserCount, 1);
      expect(lastUpdatedUser?.caurisBalance, 850);
      expect(refreshWalletCount, 1);

      // Re-checking same completed reference stays idempotent
      final repeat = await orchestrator.checkStatusOnce('MTX-POLL-1');
      expect(repeat.isCompleted, isTrue);
      expect(updateUserCount, 1);
      expect(refreshWalletCount, 1);
    });

    test('supports M4 Safe Dates booking CheckoutSession and resolves idempotently on WS race', () async {
      final bookingSession = CheckoutSession.fromBookingResponse(
        safeDateBookingResponseJson(reference: 'MTX-DATE-01'),
        paymentMethod: 'orange_money',
      );

      when(() => repo.checkPaymentStatus('MTX-DATE-01')).thenAnswer(
        (_) async => PaymentStatusResult.fromJson(
          paymentStatusJson(
            reference: 'MTX-DATE-01',
            status: 'pending',
            fulfilled: 0,
            grantedSummary: '',
          ),
        ),
      );

      final orchestrator = createOrchestrator(
        pollInterval: const Duration(milliseconds: 50),
      );

      final future = orchestrator.awaitCompletion(session: bookingSession);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      wsController.add(
        const WsPaymentCompleted(
          reference: 'MTX-DATE-01',
          grantedSummary: 'Réservation Safe Date confirmée (MTX-DATE-01)',
        ),
      );

      final outcome = await future;
      expect(outcome.isCompleted, isTrue);
      expect(
        outcome.grantedSummary,
        'Réservation Safe Date confirmée (MTX-DATE-01)',
      );
      expect(refreshMeCount, 1);
      expect(refreshWalletCount, 1);

      // Even if a late poll returns completed with empty grantedSummary,
      // orchestrator keeps non-empty WS summary and does not re-sync.
      when(() => repo.checkPaymentStatus('MTX-DATE-01')).thenAnswer(
        (_) async => PaymentStatusResult.fromJson(
          paymentStatusJson(
            reference: 'MTX-DATE-01',
            status: 'completed',
            fulfilled: 1,
            grantedSummary: '',
          ),
        ),
      );
      final lateCheck = await orchestrator.checkStatusOnce('MTX-DATE-01');
      expect(
        lateCheck.grantedSummary,
        'Réservation Safe Date confirmée (MTX-DATE-01)',
      );
      expect(refreshWalletCount, 1);
    });

    test('terminates immediately on failed/cancelled/expired status', () async {
      final session = CheckoutSession.fromCheckoutResponse(
        checkoutResponseJson(reference: 'MTX-FAIL-1'),
      );
      when(() => repo.checkPaymentStatus('MTX-FAIL-1')).thenAnswer(
        (_) async => PaymentStatusResult.fromJson(
          paymentStatusJson(
            reference: 'MTX-FAIL-1',
            status: 'failed',
            fulfilled: 0,
            grantedSummary: '',
          ),
        ),
      );

      final orchestrator = createOrchestrator();
      final outcome = await orchestrator.awaitCompletion(session: session);

      expect(outcome.status, CheckoutOutcomeStatus.failed);
      expect(outcome.errorMessage, contains('failed'));
      verify(() => repo.checkPaymentStatus('MTX-FAIL-1')).called(1);
    });

    test('completeSandbox enforces paymentSandboxUi && simulated gate', () async {
      final liveSession = CheckoutSession.fromCheckoutResponse(
        checkoutResponseJson(reference: 'MTX-LIVE', simulated: false),
      );
      final simSession = CheckoutSession.fromCheckoutResponse(
        checkoutResponseJson(reference: 'MTX-SIM', simulated: true),
      );

      final orchestrator = createOrchestrator();

      // paymentSandboxUi is false -> throws SANDBOX_DISABLED
      expect(orchestrator.canUseSandboxUi(simSession), isFalse);
      await expectLater(
        () => orchestrator.completeSandbox(
          session: simSession,
          paymentMethod: 'wave',
        ),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'SANDBOX_DISABLED'),
        ),
      );

      // Enable paymentSandboxUi, still blocked for non-simulated session
      activeConfig = sandboxUiEnabledConfig;
      expect(orchestrator.canUseSandboxUi(liveSession), isFalse);
      expect(orchestrator.canUseSandboxUi(simSession), isTrue);

      when(
        () => repo.completeSandbox(
          reference: 'MTX-SIM',
          paymentMethod: 'wave',
          outcome: 'success',
        ),
      ).thenAnswer(
        (_) async => SandboxCompleteResult(
          webhookVerified: true,
          eventType: 'payment.success',
          grantedSummary: 'Pass Babi Gold • 1 Mois activé + 500 Cauris',
          order: PaymentOrder.fromJson(
            paymentStatusJson(reference: 'MTX-SIM')['order']!
                as Map<String, dynamic>,
          ),
          user: buildKouameUser(caurisBalance: 850),
        ),
      );

      final outcome = await orchestrator.completeSandbox(
        session: simSession,
        paymentMethod: 'wave',
      );
      expect(outcome.isCompleted, isTrue);
      expect(updateUserCount, 1);
      expect(refreshWalletCount, 1);
    });
  });
}
