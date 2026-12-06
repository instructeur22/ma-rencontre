import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/ws/realtime_socket.dart';
import '../../auth/application/auth_controller.dart';
import '../../discover/data/discover_models.dart';
import '../../discover/data/discover_repository.dart';
import '../data/likes_models.dart';
import '../data/likes_repository.dart';

class LikesState {
  const LikesState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isRevealingUserId,
    this.isLikingBackUserId,
    this.matches = const <MatchModel>[],
    this.admirers = const <AdmirerItem>[],
    this.isVip = false,
    this.revealCostCauris = 120,
    this.pendingMatch,
    this.errorMessage,
    this.errorTick = 0,
    this.infoMessage,
    this.infoTick = 0,
    this.wsMatchToast,
    this.wsMatchToastTick = 0,
    this.insufficientCaurisTick = 0,
  });

  final bool isLoading;
  final bool isRefreshing;
  final String? isRevealingUserId;
  final String? isLikingBackUserId;
  final List<MatchModel> matches;
  final List<AdmirerItem> admirers;
  final bool isVip;
  final int revealCostCauris;
  final MatchModel? pendingMatch;
  final String? errorMessage;
  final int errorTick;
  final String? infoMessage;
  final int infoTick;
  final String? wsMatchToast;
  final int wsMatchToastTick;
  final int insufficientCaurisTick;

  LikesState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    String? isRevealingUserId,
    bool clearRevealingUser = false,
    String? isLikingBackUserId,
    bool clearLikingBackUser = false,
    List<MatchModel>? matches,
    List<AdmirerItem>? admirers,
    bool? isVip,
    int? revealCostCauris,
    MatchModel? pendingMatch,
    bool clearPendingMatch = false,
    String? errorMessage,
    bool clearError = false,
    int? errorTick,
    String? infoMessage,
    bool clearInfo = false,
    int? infoTick,
    String? wsMatchToast,
    bool clearWsMatchToast = false,
    int? wsMatchToastTick,
    int? insufficientCaurisTick,
  }) {
    return LikesState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isRevealingUserId: clearRevealingUser
          ? null
          : (isRevealingUserId ?? this.isRevealingUserId),
      isLikingBackUserId: clearLikingBackUser
          ? null
          : (isLikingBackUserId ?? this.isLikingBackUserId),
      matches: matches ?? this.matches,
      admirers: admirers ?? this.admirers,
      isVip: isVip ?? this.isVip,
      revealCostCauris: revealCostCauris ?? this.revealCostCauris,
      pendingMatch:
          clearPendingMatch ? null : (pendingMatch ?? this.pendingMatch),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorTick: errorTick ?? this.errorTick,
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
      infoTick: infoTick ?? this.infoTick,
      wsMatchToast:
          clearWsMatchToast ? null : (wsMatchToast ?? this.wsMatchToast),
      wsMatchToastTick: wsMatchToastTick ?? this.wsMatchToastTick,
      insufficientCaurisTick:
          insufficientCaurisTick ?? this.insufficientCaurisTick,
    );
  }
}

class LikesController extends Notifier<LikesState> {
  LikesController({this.autoLoad = true});

  final bool autoLoad;
  StreamSubscription<WsEvent>? _wsSub;
  bool _initialLoadTriggered = false;
  final Set<String> _recentlyMatchedIds = <String>{};

  LikesRepository get _repo => ref.read(likesRepositoryProvider);
  DiscoverRepository get _discoverRepo => ref.read(discoverRepositoryProvider);
  RealtimeSocket get _socket => ref.read(realtimeSocketProvider);

  @override
  LikesState build() {
    _wsSub?.cancel();
    _wsSub = _socket.events.listen(_handleWsEvent);

    ref.onDispose(() {
      _wsSub?.cancel();
    });

    if (autoLoad && !_initialLoadTriggered) {
      _initialLoadTriggered = true;
      Future.microtask(() => loadAll());
    }

    return LikesState(isLoading: autoLoad);
  }

  void _handleWsEvent(WsEvent event) {
    if (!ref.mounted) {
      return;
    }
    if (event is WsMatch) {
      if (!_recentlyMatchedIds.contains(event.matchId)) {
        final partnerName = event.partner['name']?.toString().trim();
        final label = (partnerName != null && partnerName.isNotEmpty)
            ? partnerName
            : 'un membre';
        state = state.copyWith(
          wsMatchToast: 'Nouveau match avec $label !',
          wsMatchToastTick: state.wsMatchToastTick + 1,
        );
      }
      unawaited(loadAll(silent: true));
    } else if (event is WsMessage) {
      unawaited(loadAll(silent: true));
    }
  }

  Future<void> loadAll({bool silent = false}) async {
    if (!ref.mounted) {
      return;
    }
    if (!silent) {
      state = state.copyWith(
        isLoading: state.matches.isEmpty && state.admirers.isEmpty,
        isRefreshing: state.matches.isNotEmpty || state.admirers.isNotEmpty,
        clearError: true,
      );
    }

    try {
      final results = await Future.wait<Object>(<Future<Object>>[
        _repo.fetchMatches(),
        _repo.fetchAdmirers(),
      ]);
      if (!ref.mounted) {
        return;
      }
      final matches = results[0] as List<MatchModel>;
      final admirersRes = results[1] as AdmirersResponse;

      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        matches: matches,
        admirers: admirersRes.admirers,
        isVip: admirersRes.isVip,
        revealCostCauris: admirersRes.revealCostCauris,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: e.isInsufficientCauris ? null : e.message,
        errorTick: e.isInsufficientCauris ? state.errorTick : state.errorTick + 1,
        insufficientCaurisTick: e.isInsufficientCauris
            ? state.insufficientCaurisTick + 1
            : state.insufficientCaurisTick,
      );
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage:
            'Impossible de charger vos matchs et admirateurs pour le moment.',
        errorTick: state.errorTick + 1,
      );
    }
  }

  Future<RevealAdmirerResult?> revealAdmirer(String userId) async {
    if (state.isRevealingUserId != null) {
      return null;
    }
    state = state.copyWith(isRevealingUserId: userId, clearError: true);

    try {
      final res = await _repo.revealAdmirer(userId);
      if (!ref.mounted) {
        return null;
      }
      _syncCaurisBalance(res.caurisBalance);

      final updatedAdmirers = state.admirers.map((item) {
        if (item.profile.id == userId) {
          return item.copyWith(
            unlocked: true,
            profile: res.profile.copyWith(blurred: false),
          );
        }
        return item;
      }).toList(growable: false);

      state = state.copyWith(
        clearRevealingUser: true,
        admirers: updatedAdmirers,
        infoMessage: 'Admirateur révélé : ${res.profile.name} !',
        infoTick: state.infoTick + 1,
      );
      unawaited(loadAll(silent: true));
      return res;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        clearRevealingUser: true,
        errorMessage: e.isInsufficientCauris ? null : e.message,
        errorTick: e.isInsufficientCauris ? state.errorTick : state.errorTick + 1,
        insufficientCaurisTick: e.isInsufficientCauris
            ? state.insufficientCaurisTick + 1
            : state.insufficientCaurisTick,
      );
      return null;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        clearRevealingUser: true,
        errorMessage: 'Impossible de révéler cet admirateur.',
        errorTick: state.errorTick + 1,
      );
      return null;
    }
  }

  Future<SwipeResult?> likeBack(String userId) async {
    if (state.isLikingBackUserId != null) {
      return null;
    }
    state = state.copyWith(isLikingBackUserId: userId, clearError: true);

    try {
      final res = await _discoverRepo.swipe(
        targetId: userId,
        action: 'like',
      );
      if (!ref.mounted) {
        return null;
      }
      _syncCaurisBalance(res.caurisBalance);

      if (res.isMatch && res.match != null) {
        _recentlyMatchedIds.add(res.match!.id);
      }

      final remainingAdmirers = state.admirers
          .where((item) => item.profile.id != userId)
          .toList(growable: false);

      state = state.copyWith(
        clearLikingBackUser: true,
        admirers: remainingAdmirers,
        pendingMatch: res.isMatch ? res.match : null,
      );
      unawaited(loadAll(silent: true));
      return res;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        clearLikingBackUser: true,
        errorMessage: e.isInsufficientCauris ? null : e.message,
        errorTick: e.isInsufficientCauris ? state.errorTick : state.errorTick + 1,
        insufficientCaurisTick: e.isInsufficientCauris
            ? state.insufficientCaurisTick + 1
            : state.insufficientCaurisTick,
      );
      return null;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        clearLikingBackUser: true,
        errorMessage: 'Impossible de valider ce match.',
        errorTick: state.errorTick + 1,
      );
      return null;
    }
  }

  void removeUserById(String targetId) {
    final updatedMatches = state.matches
        .where((m) => m.partner.id != targetId)
        .toList(growable: false);
    final updatedAdmirers = state.admirers
        .where((a) => a.profile.id != targetId)
        .toList(growable: false);
    state = state.copyWith(
      matches: updatedMatches,
      admirers: updatedAdmirers,
    );
  }

  void clearPendingMatch() {
    if (state.pendingMatch != null) {
      state = state.copyWith(clearPendingMatch: true);
    }
  }

  void clearMessages() {
    state = state.copyWith(
      clearError: true,
      clearInfo: true,
      clearWsMatchToast: true,
    );
  }

  void _syncCaurisBalance(int? balance) {
    if (balance == null) {
      return;
    }
    final user = ref.read(authControllerProvider).user;
    if (user != null) {
      ref.read(authControllerProvider.notifier).updateUser(
            user.copyWith(caurisBalance: balance),
          );
    }
  }
}

final likesControllerProvider =
    NotifierProvider<LikesController, LikesState>(
  LikesController.new,
);
