import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/ws/realtime_socket.dart';
import '../../auth/application/auth_controller.dart';
import '../data/iap_billing_adapter.dart';
import '../data/payment_models.dart';
import '../data/wallet_repository.dart';

class WalletState {
  const WalletState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isCheckingIn = false,
    this.isLoadingIap = false,
    this.isPurchasingIap = false,
    this.catalog,
    this.wallet,
    this.selectedMethodCode = 'wave',
    this.checkinNotice,
    this.checkinSuccess = false,
    this.alreadyClaimedToday = false,
    this.errorMessage,
    this.iapCapabilities,
    this.iapProducts = const <StoreProductInfo>[],
    this.iapStatusMessage,
    this.lastCompletedReference,
    this.lastGrantedSummary,
  });

  final bool isLoading;
  final bool isRefreshing;
  final bool isCheckingIn;
  final bool isLoadingIap;
  final bool isPurchasingIap;
  final StoreCatalog? catalog;
  final WalletSummary? wallet;
  final String selectedMethodCode;
  final String? checkinNotice;
  final bool checkinSuccess;
  final bool alreadyClaimedToday;
  final String? errorMessage;
  final StoreBillingCapabilities? iapCapabilities;
  final List<StoreProductInfo> iapProducts;
  final String? iapStatusMessage;
  final String? lastCompletedReference;
  final String? lastGrantedSummary;

  WalletState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isCheckingIn,
    bool? isLoadingIap,
    bool? isPurchasingIap,
    StoreCatalog? catalog,
    WalletSummary? wallet,
    String? selectedMethodCode,
    String? checkinNotice,
    bool clearCheckinNotice = false,
    bool? checkinSuccess,
    bool? alreadyClaimedToday,
    String? errorMessage,
    bool clearError = false,
    StoreBillingCapabilities? iapCapabilities,
    List<StoreProductInfo>? iapProducts,
    String? iapStatusMessage,
    bool clearIapStatus = false,
    String? lastCompletedReference,
    String? lastGrantedSummary,
  }) {
    return WalletState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isCheckingIn: isCheckingIn ?? this.isCheckingIn,
      isLoadingIap: isLoadingIap ?? this.isLoadingIap,
      isPurchasingIap: isPurchasingIap ?? this.isPurchasingIap,
      catalog: catalog ?? this.catalog,
      wallet: wallet ?? this.wallet,
      selectedMethodCode: selectedMethodCode ?? this.selectedMethodCode,
      checkinNotice:
          clearCheckinNotice ? null : (checkinNotice ?? this.checkinNotice),
      checkinSuccess: checkinSuccess ?? this.checkinSuccess,
      alreadyClaimedToday: alreadyClaimedToday ?? this.alreadyClaimedToday,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      iapCapabilities: iapCapabilities ?? this.iapCapabilities,
      iapProducts: iapProducts ?? this.iapProducts,
      iapStatusMessage:
          clearIapStatus ? null : (iapStatusMessage ?? this.iapStatusMessage),
      lastCompletedReference:
          lastCompletedReference ?? this.lastCompletedReference,
      lastGrantedSummary: lastGrantedSummary ?? this.lastGrantedSummary,
    );
  }
}

class WalletController extends Notifier<WalletState> {
  WalletController({
    this.autoLoad = true,
    DateTime Function()? utcClock,
  }) : _utcClock = utcClock ?? _defaultUtcClock;

  static DateTime _defaultUtcClock() => DateTime.now().toUtc();

  final bool autoLoad;
  final DateTime Function() _utcClock;

  StreamSubscription<WsEvent>? _wsSub;
  StreamSubscription<StorePurchaseUpdate>? _iapSub;
  bool _disposed = false;
  bool _initialLoadTriggered = false;

  WalletRepository get _repo => ref.read(walletRepositoryProvider);
  DigitalStoreBillingPort get _billing => ref.read(digitalStoreBillingProvider);
  RealtimeSocket get _socket => ref.read(realtimeSocketProvider);

  String get _utcTodayString {
    final now = _utcClock().toUtc();
    final yyyy = now.year.toString().padLeft(4, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return '$yyyy-$mm-$dd';
  }

  @override
  WalletState build() {
    _disposed = false;
    _wsSub?.cancel();
    _wsSub = _socket.events.listen((event) {
      if (event is WsPaymentCompleted) {
        unawaited(handlePaymentCompletedEvent(event));
      }
    });

    _iapSub?.cancel();
    _iapSub = _billing.updates.listen(_handleIapUpdate);

    ref.onDispose(() {
      _disposed = true;
      _wsSub?.cancel();
      _iapSub?.cancel();
    });

    if (autoLoad && !_initialLoadTriggered) {
      _initialLoadTriggered = true;
      Future.microtask(loadAll);
    }

    return WalletState(isLoading: autoLoad);
  }

  Future<void> loadAll() async {
    if (_disposed) {
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final results = await Future.wait<Object>(<Future<Object>>[
        _repo.getCatalog(),
        _repo.getWallet(),
      ]);
      if (_disposed) {
        return;
      }

      final catalog = results[0] as StoreCatalog;
      final wallet = results[1] as WalletSummary;
      _syncAuthUser(wallet);

      final defaultMethod = catalog.findPaymentMethod(state.selectedMethodCode);
      final claimedToday = wallet.user.lastCheckinDate == _utcTodayString;

      state = state.copyWith(
        isLoading: false,
        catalog: catalog,
        wallet: wallet,
        selectedMethodCode: defaultMethod?.code ?? state.selectedMethodCode,
        alreadyClaimedToday: claimedToday,
        clearError: true,
      );

      await loadIapReadiness();
    } on ApiException catch (e) {
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            'Impossible de charger le portefeuille Cauris pour le moment.',
      );
    }
  }

  Future<void> refresh() async {
    if (_disposed) {
      return;
    }
    state = state.copyWith(isRefreshing: true, clearError: true);

    try {
      final catalogFuture = state.catalog == null
          ? _repo.getCatalog()
          : Future<StoreCatalog>.value(state.catalog!);
      final results = await Future.wait<Object>(<Future<Object>>[
        catalogFuture,
        _repo.getWallet(),
      ]);
      if (_disposed) {
        return;
      }

      final catalog = results[0] as StoreCatalog;
      final wallet = results[1] as WalletSummary;
      _syncAuthUser(wallet);

      state = state.copyWith(
        isRefreshing: false,
        catalog: catalog,
        wallet: wallet,
        alreadyClaimedToday: wallet.user.lastCheckinDate == _utcTodayString,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        isRefreshing: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        isRefreshing: false,
        errorMessage: 'Échec de l’actualisation du portefeuille.',
      );
    }
  }

  void selectPaymentMethod(String methodCode) {
    state = state.copyWith(selectedMethodCode: methodCode);
  }

  void clearCheckinNotice() {
    state = state.copyWith(clearCheckinNotice: true);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<DailyCheckinResult?> claimDailyCheckin() async {
    if (_disposed || state.isCheckingIn) {
      return null;
    }
    state = state.copyWith(isCheckingIn: true, clearError: true);

    try {
      final result = await _repo.claimDailyCheckin();
      if (_disposed) {
        return result;
      }

      final today = _utcTodayString;
      final currentAuthUser = ref.read(authControllerProvider).user;
      final currentWallet = state.wallet;
      final resolvedBalance = result.hasBalance
          ? result.balance
          : (currentAuthUser?.caurisBalance ??
              currentWallet?.user.caurisBalance ??
              0);
      final resolvedStreak = result.hasStreak
          ? result.streak
          : (currentAuthUser?.checkinStreak ??
              currentWallet?.user.checkinStreak ??
              0);

      if (currentAuthUser != null) {
        final updatedUser = currentAuthUser.copyWith(
          caurisBalance: resolvedBalance,
          checkinStreak: resolvedStreak,
          lastCheckinDate: today,
        );
        ref.read(authControllerProvider.notifier).updateUser(updatedUser);
      }

      final updatedWallet = currentWallet == null
          ? null
          : WalletSummary(
              user: currentWallet.user.copyWith(
                caurisBalance: resolvedBalance,
                checkinStreak: resolvedStreak,
                lastCheckinDate: today,
              ),
              transactions: currentWallet.transactions,
              orders: currentWallet.orders,
            );

      state = state.copyWith(
        isCheckingIn: false,
        wallet: updatedWallet,
        checkinNotice: result.message.isNotEmpty
            ? result.message
            : (result.alreadyClaimed
                ? 'Bonus du jour déjà réclamé ! Reviens demain.'
                : '+${result.reward} Cauris offerts !'),
        checkinSuccess: result.ok && !result.alreadyClaimed,
        alreadyClaimedToday: true,
        clearError: true,
      );

      if (result.ok && !result.alreadyClaimed) {
        try {
          final latestWallet = await _repo.getWallet();
          if (!_disposed) {
            _syncAuthUser(latestWallet);
            state = state.copyWith(wallet: latestWallet);
          }
        } catch (_) {
          // Keep optimistic updated balance/streak if history reload fails.
        }
      }

      return result;
    } on ApiException catch (e) {
      if (_disposed) {
        return null;
      }
      state = state.copyWith(
        isCheckingIn: false,
        errorMessage: e.message,
      );
      return null;
    } catch (_) {
      if (_disposed) {
        return null;
      }
      state = state.copyWith(
        isCheckingIn: false,
        errorMessage: 'Impossible de réclamer le bonus quotidien.',
      );
      return null;
    }
  }

  Future<void> loadIapReadiness() async {
    if (_disposed) {
      return;
    }
    state = state.copyWith(isLoadingIap: true);
    try {
      final capabilities = await _billing.getCapabilities();
      List<StoreProductInfo> products = const <StoreProductInfo>[];
      if (capabilities.storeAvailable) {
        products = await _billing.loadProducts();
      }
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        isLoadingIap: false,
        iapCapabilities: capabilities,
        iapProducts: products,
      );
    } catch (_) {
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        isLoadingIap: false,
        iapStatusMessage:
            'Impossible d’interroger le Store natif sur cet appareil.',
      );
    }
  }

  Future<bool> purchaseViaStore(String sku) async {
    if (_disposed) {
      return false;
    }
    state = state.copyWith(
      isPurchasingIap: true,
      iapStatusMessage: 'Ouverture du Store pour $sku…',
    );
    try {
      final userId = ref.read(authControllerProvider).user?.id;
      final started = await _billing.purchaseProduct(
        sku,
        applicationUserName: userId,
      );
      if (!_disposed && !started) {
        state = state.copyWith(
          isPurchasingIap: false,
          iapStatusMessage:
              'Produit Store indisponible en test local. Utilisez GeniusPay ci-dessus.',
        );
      }
      return started;
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          isPurchasingIap: false,
          iapStatusMessage: 'Achat Store impossible pour le moment.',
        );
      }
      return false;
    }
  }

  Future<void> restoreStorePurchases() async {
    if (_disposed) {
      return;
    }
    state = state.copyWith(
      isLoadingIap: true,
      iapStatusMessage: 'Vérification des achats Store précédents…',
    );
    try {
      final userId = ref.read(authControllerProvider).user?.id;
      await _billing.restorePurchases(applicationUserName: userId);
      if (!_disposed) {
        state = state.copyWith(
          isLoadingIap: false,
          iapStatusMessage:
              'Demande de restauration envoyée au Store (en attente de synchronisation serveur).',
        );
      }
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          isLoadingIap: false,
          iapStatusMessage: 'Restauration Store indisponible pour le moment.',
        );
      }
    }
  }

  void _handleIapUpdate(StorePurchaseUpdate update) {
    if (_disposed) {
      return;
    }
    String message;
    switch (update.status) {
      case StorePurchaseStatus.pending:
        message = 'Achat Store en cours de validation pour ${update.sku}…';
      case StorePurchaseStatus.purchased:
      case StorePurchaseStatus.restored:
        message = update.syncResult?.message ??
            'Reçu Store enregistré pour ${update.sku}.';
      case StorePurchaseStatus.error:
        message = update.errorMessage ??
            'Erreur Store lors de l’achat de ${update.sku}.';
      case StorePurchaseStatus.canceled:
        message = 'Achat Store annulé.';
    }

    state = state.copyWith(
      isPurchasingIap: update.status == StorePurchaseStatus.pending,
      iapStatusMessage: message,
    );
  }

  Future<void> handlePaymentCompletedEvent(WsPaymentCompleted event) async {
    if (_disposed) {
      return;
    }
    state = state.copyWith(
      lastCompletedReference: event.reference,
      lastGrantedSummary: event.grantedSummary,
    );

    try {
      await ref.read(authControllerProvider.notifier).refreshMe();
    } catch (_) {
      // Non-fatal if /auth/me fails transiently; wallet refresh follows.
    }
    await refresh();
  }

  void _syncAuthUser(WalletSummary wallet) {
    if (wallet.user.id.isNotEmpty) {
      ref.read(authControllerProvider.notifier).updateUser(wallet.user);
    }
  }
}

final walletControllerProvider =
    NotifierProvider<WalletController, WalletState>(
  WalletController.new,
);
