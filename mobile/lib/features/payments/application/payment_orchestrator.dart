import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/ws/realtime_socket.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_models.dart';
import '../data/geniuspay_checkout_launcher.dart';
import '../data/payment_models.dart';
import '../data/wallet_repository.dart';
import '../presentation/widgets/geniuspay_checkout_sheet.dart';
import 'wallet_controller.dart';

enum CheckoutOutcomeStatus { completed, failed, cancelled, pending }

class CheckoutOutcome {
  const CheckoutOutcome({
    required this.status,
    required this.reference,
    this.grantedSummary = '',
    this.errorMessage,
    this.order,
  });

  final CheckoutOutcomeStatus status;
  final String reference;
  final String grantedSummary;
  final String? errorMessage;
  final PaymentOrder? order;

  bool get isCompleted => status == CheckoutOutcomeStatus.completed;
}

class PaymentOrchestrator {
  PaymentOrchestrator({
    required WalletRepository walletRepository,
    required GeniusPayCheckoutLauncher checkoutLauncher,
    required RealtimeSocket realtimeSocket,
    required this._readPublicConfig,
    required this._onUpdateUser,
    required this._onRefreshMe,
    required this._onRefreshWallet,
    this.pollInterval = const Duration(seconds: 3),
    this.maxPollAttempts = 20,
  })  : _repo = walletRepository,
        _launcher = checkoutLauncher,
        _socket = realtimeSocket;

  final WalletRepository _repo;
  final GeniusPayCheckoutLauncher _launcher;
  final RealtimeSocket _socket;
  final PublicConfig Function() _readPublicConfig;
  final void Function(UserSelf user) _onUpdateUser;
  final Future<void> Function() _onRefreshMe;
  final Future<void> Function() _onRefreshWallet;
  final Duration pollInterval;
  final int maxPollAttempts;

  final Map<String, CheckoutOutcome> _settledOutcomes =
      <String, CheckoutOutcome>{};
  final Set<String> _syncedReferences = <String>{};

  GeniusPayCheckoutLauncher get launcher => _launcher;
  Stream<WsEvent> get wsEvents => _socket.events;
  PublicConfig get publicConfig => _readPublicConfig();

  bool canUseSandboxUi(CheckoutSession session) {
    return publicConfig.paymentSandboxUi && session.simulated;
  }

  /// Creates a Store checkout session (`POST /payments/checkout`).
  Future<CheckoutSession> createStoreCheckoutSession({
    required String itemCode,
    required String itemTitle,
    required String paymentMethod,
    required String customerPhone,
  }) {
    return _repo.initiateCheckout(
      itemCode: itemCode,
      paymentMethod: paymentMethod,
      customerPhone: customerPhone,
      itemTitle: itemTitle,
    );
  }

  /// Initiates a Store checkout (`POST /payments/checkout`) and opens the
  /// GeniusPay checkout + polling flow.
  Future<CheckoutOutcome> startStoreCheckout({
    required BuildContext context,
    required String itemCode,
    required String itemTitle,
    required String paymentMethod,
    required String customerPhone,
  }) async {
    final session = await createStoreCheckoutSession(
      itemCode: itemCode,
      itemTitle: itemTitle,
      paymentMethod: paymentMethod,
      customerPhone: customerPhone,
    );
    if (!context.mounted) {
      return CheckoutOutcome(
        status: CheckoutOutcomeStatus.pending,
        reference: session.reference,
      );
    }
    return openCheckoutAndPoll(
      context: context,
      session: session,
      itemTitle: itemTitle,
      paymentMethod: paymentMethod,
    );
  }

  /// Unified GeniusPay checkout + WebView/browser launch + status polling +
  /// WebSocket listener, reusable by both M5 Store and M4 Safe Dates bookings.
  Future<CheckoutOutcome> openCheckoutAndPoll({
    required BuildContext context,
    required CheckoutSession session,
    required String itemTitle,
    String paymentMethod = 'wave',
  }) async {
    final cached = _settledOutcomes[session.reference];
    if (cached != null && cached.isCompleted) {
      return cached;
    }

    final result = await showModalBottomSheet<CheckoutOutcome>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return GeniusPayCheckoutSheet(
          orchestrator: this,
          session: session,
          itemTitle: itemTitle.isNotEmpty ? itemTitle : session.itemTitle,
          paymentMethod: paymentMethod,
        );
      },
    );

    return result ??
        _settledOutcomes[session.reference] ??
        CheckoutOutcome(
          status: CheckoutOutcomeStatus.cancelled,
          reference: session.reference,
        );
  }

  /// Performs a single status verification (`GET /payments/:reference/status`)
  /// and synchronizes auth/wallet once if completed.
  Future<CheckoutOutcome> checkStatusOnce(String reference) async {
    final existing = _settledOutcomes[reference];
    if (existing != null && existing.isCompleted) {
      return existing;
    }

    final statusResult = await _repo.checkPaymentStatus(reference);
    if (statusResult.isCompleted) {
      return _finalizeSuccess(
        reference: reference,
        grantedSummary: statusResult.grantedSummary,
        order: statusResult.order,
        user: statusResult.user,
      );
    }
    if (statusResult.isTerminalFailure) {
      final outcome = CheckoutOutcome(
        status: CheckoutOutcomeStatus.failed,
        reference: reference,
        order: statusResult.order,
        errorMessage:
            'Transaction ${statusResult.order.reference} terminée avec le statut : ${statusResult.order.status}.',
      );
      _settledOutcomes[reference] = outcome;
      return outcome;
    }

    return CheckoutOutcome(
      status: CheckoutOutcomeStatus.pending,
      reference: reference,
      order: statusResult.order,
    );
  }

  /// Completes a local sandbox simulated checkout (`POST /payments/sandbox/complete`).
  /// Strictly gated by `publicConfig.paymentSandboxUi && session.simulated`.
  Future<CheckoutOutcome> completeSandbox({
    required CheckoutSession session,
    required String paymentMethod,
    String outcome = 'success',
  }) async {
    if (!canUseSandboxUi(session)) {
      throw const ApiException(
        statusCode: 403,
        code: 'SANDBOX_DISABLED',
        message: 'Le simulateur Sandbox est désactivé sur cet environnement.',
      );
    }

    final result = await _repo.completeSandbox(
      reference: session.reference,
      paymentMethod: paymentMethod,
      outcome: outcome,
    );

    if (result.order.isCompleted) {
      return _finalizeSuccess(
        reference: session.reference,
        grantedSummary: result.grantedSummary,
        order: result.order,
        user: result.user,
      );
    }

    final failedOutcome = CheckoutOutcome(
      status: CheckoutOutcomeStatus.failed,
      reference: session.reference,
      order: result.order,
      errorMessage:
          'Paiement simulé terminé avec le statut : ${result.order.status}.',
    );
    _settledOutcomes[session.reference] = failedOutcome;
    return failedOutcome;
  }

  /// Headless polling + WebSocket race coordinator for programmatic & test use.
  Future<CheckoutOutcome> awaitCompletion({
    required CheckoutSession session,
    bool Function()? isCancelled,
  }) async {
    final existing = _settledOutcomes[session.reference];
    if (existing != null && existing.isCompleted) {
      return existing;
    }

    final completer = Completer<CheckoutOutcome>();
    StreamSubscription<WsEvent>? wsSub;
    Timer? pollTimer;
    var attempts = 0;
    var pollingInFlight = false;

    Future<void> finish(CheckoutOutcome outcome) async {
      if (!completer.isCompleted) {
        completer.complete(outcome);
      }
      pollTimer?.cancel();
      await wsSub?.cancel();
    }

    wsSub = _socket.events.listen((event) async {
      if (event is WsPaymentCompleted &&
          event.reference == session.reference) {
        final outcome = await settleFromWsEvent(event);
        await finish(outcome);
      }
    });

    Future<void> runPoll() async {
      if (completer.isCompleted || pollingInFlight) {
        return;
      }
      if (isCancelled?.call() ?? false) {
        await finish(
          CheckoutOutcome(
            status: CheckoutOutcomeStatus.cancelled,
            reference: session.reference,
          ),
        );
        return;
      }

      pollingInFlight = true;
      attempts++;
      try {
        final outcome = await checkStatusOnce(session.reference);
        if (outcome.isCompleted ||
            outcome.status == CheckoutOutcomeStatus.failed) {
          await finish(outcome);
          return;
        }
        if (attempts >= maxPollAttempts) {
          await finish(outcome);
        }
      } catch (e) {
        if (attempts >= maxPollAttempts) {
          await finish(
            CheckoutOutcome(
              status: CheckoutOutcomeStatus.pending,
              reference: session.reference,
              errorMessage: e is ApiException
                  ? e.message
                  : 'Impossible de vérifier le statut GeniusPay.',
            ),
          );
        }
      } finally {
        pollingInFlight = false;
      }
    }

    await runPoll();
    if (!completer.isCompleted) {
      pollTimer = Timer.periodic(pollInterval, (_) => unawaited(runPoll()));
    }

    return completer.future;
  }

  /// Idempotently handles a [WsPaymentCompleted] push for [event.reference].
  Future<CheckoutOutcome> settleFromWsEvent(WsPaymentCompleted event) {
    return _finalizeSuccess(
      reference: event.reference,
      grantedSummary: event.grantedSummary,
    );
  }

  Future<CheckoutOutcome> _finalizeSuccess({
    required String reference,
    required String grantedSummary,
    PaymentOrder? order,
    UserSelf? user,
  }) async {
    final existing = _settledOutcomes[reference];
    if (existing != null && existing.isCompleted) {
      final resolvedSummary = existing.grantedSummary.isNotEmpty
          ? existing.grantedSummary
          : grantedSummary;
      final updated = CheckoutOutcome(
        status: CheckoutOutcomeStatus.completed,
        reference: reference,
        grantedSummary: resolvedSummary,
        order: order ?? existing.order,
      );
      _settledOutcomes[reference] = updated;
      return updated;
    }

    final outcome = CheckoutOutcome(
      status: CheckoutOutcomeStatus.completed,
      reference: reference,
      grantedSummary: grantedSummary,
      order: order,
    );
    // Register synchronously before awaiting network refreshes so concurrent
    // WS + polling events cannot trigger duplicate user/wallet syncs.
    _settledOutcomes[reference] = outcome;

    if (!_syncedReferences.contains(reference)) {
      _syncedReferences.add(reference);
      if (user != null) {
        _onUpdateUser(user);
      } else {
        try {
          await _onRefreshMe();
        } catch (_) {
          // Non-fatal if /auth/me transiently fails.
        }
      }
      try {
        await _onRefreshWallet();
      } catch (_) {
        // Non-fatal if /wallet refresh transiently fails.
      }
    }

    return outcome;
  }
}

final paymentOrchestratorProvider = Provider<PaymentOrchestrator>((ref) {
  return PaymentOrchestrator(
    walletRepository: ref.watch(walletRepositoryProvider),
    checkoutLauncher: ref.watch(geniusPayCheckoutLauncherProvider),
    realtimeSocket: ref.watch(realtimeSocketProvider),
    readPublicConfig: () => ref.read(authControllerProvider).publicConfig,
    onUpdateUser: (user) =>
        ref.read(authControllerProvider.notifier).updateUser(user),
    onRefreshMe: () => ref.read(authControllerProvider.notifier).refreshMe(),
    onRefreshWallet: () =>
        ref.read(walletControllerProvider.notifier).refresh(),
  );
});
