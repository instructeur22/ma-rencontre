import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/ws/realtime_socket.dart';
import '../../auth/application/auth_controller.dart';
import '../../payments/data/payment_models.dart';
import '../data/dates_models.dart';
import '../data/dates_repository.dart';

class DatesState {
  const DatesState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isUpdatingMood = false,
    this.isCreatingBooking = false,
    this.selectedCommune = 'all',
    this.spots = const <SafeDateSpot>[],
    this.myBookings = const <DateBooking>[],
    this.tonightMembers = const <TonightMember>[],
    this.errorMessage,
    this.infoMessage,
  });

  final bool isLoading;
  final bool isRefreshing;
  final bool isUpdatingMood;
  final bool isCreatingBooking;
  final String selectedCommune;
  final List<SafeDateSpot> spots;
  final List<DateBooking> myBookings;
  final List<TonightMember> tonightMembers;
  final String? errorMessage;
  final String? infoMessage;

  DatesState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isUpdatingMood,
    bool? isCreatingBooking,
    String? selectedCommune,
    List<SafeDateSpot>? spots,
    List<DateBooking>? myBookings,
    List<TonightMember>? tonightMembers,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return DatesState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isUpdatingMood: isUpdatingMood ?? this.isUpdatingMood,
      isCreatingBooking: isCreatingBooking ?? this.isCreatingBooking,
      selectedCommune: selectedCommune ?? this.selectedCommune,
      spots: spots ?? this.spots,
      myBookings: myBookings ?? this.myBookings,
      tonightMembers: tonightMembers ?? this.tonightMembers,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

class DatesController extends Notifier<DatesState> {
  DatesController({this.autoLoad = true});

  final bool autoLoad;
  StreamSubscription<WsEvent>? _wsSub;
  bool _initialLoadTriggered = false;

  DatesRepository get _repo => ref.read(datesRepositoryProvider);
  RealtimeSocket get _socket => ref.read(realtimeSocketProvider);

  @override
  DatesState build() {
    _wsSub?.cancel();
    _wsSub = _socket.events.listen((event) {
      if (event is WsPaymentCompleted) {
        unawaited(refreshSpotsOnly());
      } else if (event is WsMatch) {
        unawaited(refreshTonightOnly());
      }
    });

    ref.onDispose(() {
      _wsSub?.cancel();
      _wsSub = null;
    });

    if (autoLoad && !_initialLoadTriggered) {
      _initialLoadTriggered = true;
      Future.microtask(loadAll);
    }

    return DatesState(isLoading: autoLoad);
  }

  Future<void> loadAll() async {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final results = await Future.wait<Object>(<Future<Object>>[
        _repo.fetchSpots(commune: state.selectedCommune),
        _repo.fetchTonightProfiles(),
      ]);
      if (!ref.mounted) {
        return;
      }

      final catalog = results[0] as SpotsCatalogResponse;
      final tonight = results[1] as List<TonightMember>;

      state = state.copyWith(
        isLoading: false,
        spots: catalog.spots,
        myBookings: catalog.myBookings,
        tonightMembers: tonight,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            'Impossible de charger les lieux Safe Dates et le radar Ce Soir.',
      );
    }
  }

  Future<void> refresh() async {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(isRefreshing: true, clearError: true);
    try {
      final results = await Future.wait<Object>(<Future<Object>>[
        _repo.fetchSpots(commune: state.selectedCommune),
        _repo.fetchTonightProfiles(),
      ]);
      if (!ref.mounted) {
        return;
      }
      final catalog = results[0] as SpotsCatalogResponse;
      final tonight = results[1] as List<TonightMember>;
      state = state.copyWith(
        isRefreshing: false,
        spots: catalog.spots,
        myBookings: catalog.myBookings,
        tonightMembers: tonight,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(isRefreshing: false, errorMessage: e.message);
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isRefreshing: false,
        errorMessage: 'Échec de l’actualisation des Safe Dates.',
      );
    }
  }

  Future<void> refreshSpotsOnly() async {
    if (!ref.mounted) {
      return;
    }
    try {
      final catalog = await _repo.fetchSpots(commune: state.selectedCommune);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        spots: catalog.spots,
        myBookings: catalog.myBookings,
      );
    } catch (_) {
      // Best-effort silent refresh after payment / WS event.
    }
  }

  Future<void> refreshTonightOnly() async {
    if (!ref.mounted) {
      return;
    }
    try {
      final tonight = await _repo.fetchTonightProfiles();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(tonightMembers: tonight);
    } catch (_) {
      // Best-effort silent refresh.
    }
  }

  Future<void> filterByCommune(String commune) async {
    if (!ref.mounted) {
      return;
    }
    final normalized = commune.trim().isEmpty ? 'all' : commune.trim();
    state = state.copyWith(
      selectedCommune: normalized,
      isRefreshing: true,
      clearError: true,
    );

    try {
      final catalog = await _repo.fetchSpots(commune: normalized);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isRefreshing: false,
        spots: catalog.spots,
        myBookings: catalog.myBookings,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isRefreshing: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isRefreshing: false,
        errorMessage: 'Impossible de filtrer les lieux Safe Date.',
      );
    }
  }

  Future<bool> updateTonightMood({
    required bool available,
    required String mood,
  }) async {
    if (!ref.mounted) {
      return false;
    }
    state = state.copyWith(
      isUpdatingMood: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final updatedUser = await _repo.updateTonightStatus(
        available: available,
        mood: mood,
      );
      if (!ref.mounted) {
        return true;
      }
      ref.read(authControllerProvider.notifier).updateUser(updatedUser);

      List<TonightMember> tonight = state.tonightMembers;
      try {
        tonight = await _repo.fetchTonightProfiles();
      } catch (_) {
        // Keep existing radar if profile list refresh transiently fails.
      }
      if (!ref.mounted) {
        return true;
      }

      state = state.copyWith(
        isUpdatingMood: false,
        tonightMembers: tonight,
        infoMessage: 'Envie du soir mise à jour !',
        clearError: true,
      );
      return true;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return false;
      }
      state = state.copyWith(
        isUpdatingMood: false,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      if (!ref.mounted) {
        return false;
      }
      state = state.copyWith(
        isUpdatingMood: false,
        errorMessage: 'Impossible de mettre à jour votre envie du soir.',
      );
      return false;
    }
  }

  Future<CheckoutSession> createBookingSession({
    required SafeDateSpot spot,
    required String bookingDate,
    required int guestsCount,
    required String paymentMethod,
    required String customerPhone,
  }) async {
    state = state.copyWith(isCreatingBooking: true, clearError: true);
    try {
      final session = await _repo.createBooking(
        spot: spot,
        bookingDate: bookingDate,
        guestsCount: guestsCount,
        paymentMethod: paymentMethod,
        customerPhone: customerPhone,
      );
      if (!ref.mounted) {
        return session;
      }
      state = state.copyWith(isCreatingBooking: false);
      unawaited(refreshSpotsOnly());
      return session;
    } catch (e) {
      if (ref.mounted) {
        state = state.copyWith(
          isCreatingBooking: false,
          errorMessage: e is ApiException
              ? e.message
              : 'Impossible de créer la réservation Safe Date.',
        );
      }
      rethrow;
    }
  }

  void removeBlockedMember(String targetId) {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      tonightMembers: state.tonightMembers
          .where((member) => member.id != targetId)
          .toList(growable: false),
    );
  }

  void clearMessages() {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(clearError: true, clearInfo: true);
  }
}

final datesControllerProvider =
    NotifierProvider<DatesController, DatesState>(DatesController.new);
