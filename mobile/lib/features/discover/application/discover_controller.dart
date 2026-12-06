import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/application/auth_controller.dart';
import '../../voice/application/voice_player_controller.dart';
import '../../voice/data/voice_models.dart';
import '../data/discover_models.dart';
import '../data/discover_repository.dart';

class DiscoverState {
  const DiscoverState({
    this.isLoading = false,
    this.isSwiping = false,
    this.isRewinding = false,
    this.profiles = const <PublicProfile>[],
    this.currentIndex = 0,
    this.filters = const DiscoverFilters.initial(),
    this.voiceFirstMode = false,
    this.unlockedVoiceIds = const <String>{},
    this.pendingMatch,
    this.errorMessage,
    this.errorTick = 0,
    this.infoMessage,
    this.infoTick = 0,
    this.insufficientCaurisTick = 0,
  });

  final bool isLoading;
  final bool isSwiping;
  final bool isRewinding;
  final List<PublicProfile> profiles;
  final int currentIndex;
  final DiscoverFilters filters;
  final bool voiceFirstMode;
  final Set<String> unlockedVoiceIds;
  final MatchModel? pendingMatch;
  final String? errorMessage;
  final int errorTick;
  final String? infoMessage;
  final int infoTick;
  final int insufficientCaurisTick;

  PublicProfile? get currentProfile =>
      currentIndex >= 0 && currentIndex < profiles.length
          ? profiles[currentIndex]
          : null;

  PublicProfile? get nextProfile =>
      currentIndex + 1 >= 0 && currentIndex + 1 < profiles.length
          ? profiles[currentIndex + 1]
          : null;

  int get remainingCount =>
      (profiles.length - currentIndex).clamp(0, profiles.length);

  bool isProfileVoiceMasked(PublicProfile profile) =>
      voiceFirstMode &&
      profile.voiceNoteUrl.trim().isNotEmpty &&
      !unlockedVoiceIds.contains(profile.id);

  DiscoverState copyWith({
    bool? isLoading,
    bool? isSwiping,
    bool? isRewinding,
    List<PublicProfile>? profiles,
    int? currentIndex,
    DiscoverFilters? filters,
    bool? voiceFirstMode,
    Set<String>? unlockedVoiceIds,
    MatchModel? pendingMatch,
    bool clearPendingMatch = false,
    String? errorMessage,
    bool clearError = false,
    int? errorTick,
    String? infoMessage,
    bool clearInfo = false,
    int? infoTick,
    int? insufficientCaurisTick,
  }) {
    return DiscoverState(
      isLoading: isLoading ?? this.isLoading,
      isSwiping: isSwiping ?? this.isSwiping,
      isRewinding: isRewinding ?? this.isRewinding,
      profiles: profiles ?? this.profiles,
      currentIndex: currentIndex ?? this.currentIndex,
      filters: filters ?? this.filters,
      voiceFirstMode: voiceFirstMode ?? this.voiceFirstMode,
      unlockedVoiceIds: unlockedVoiceIds ?? this.unlockedVoiceIds,
      pendingMatch:
          clearPendingMatch ? null : (pendingMatch ?? this.pendingMatch),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorTick: errorTick ?? this.errorTick,
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
      infoTick: infoTick ?? this.infoTick,
      insufficientCaurisTick:
          insufficientCaurisTick ?? this.insufficientCaurisTick,
    );
  }
}

class DiscoverController extends Notifier<DiscoverState> {
  DiscoverController({this.autoLoad = true});

  final bool autoLoad;
  bool _initialLoadTriggered = false;

  DiscoverRepository get _repo => ref.read(discoverRepositoryProvider);

  @override
  DiscoverState build() {
    ref.listen<VoicePlaybackState>(
      voicePlayerControllerProvider,
      (previous, next) {
        final activeId = next.activeId;
        if (next.hasUnlockedVocal &&
            activeId != null &&
            activeId.isNotEmpty &&
            !state.unlockedVoiceIds.contains(activeId)) {
          final updatedIds = <String>{...state.unlockedVoiceIds, activeId};
          state = state.copyWith(
            unlockedVoiceIds: updatedIds,
            infoMessage: 'Portrait révélé après écoute vocale !',
            infoTick: state.infoTick + 1,
          );
        }
      },
    );

    if (autoLoad && !_initialLoadTriggered) {
      _initialLoadTriggered = true;
      Future.microtask(() => loadDiscover());
    }

    return DiscoverState(isLoading: autoLoad);
  }

  Future<void> stopVoicePlayback() async {
    try {
      await ref.read(voicePlayerControllerProvider.notifier).stop();
    } catch (_) {
      // Best-effort cleanup if audio player is uninitialized or disposing.
    }
  }

  Future<void> loadDiscover({bool? includeSwiped}) async {
    await stopVoicePlayback();
    if (!ref.mounted) {
      return;
    }

    final effectiveFilters = includeSwiped == null
        ? state.filters
        : state.filters.copyWith(includeSwiped: includeSwiped);

    state = state.copyWith(
      isLoading: true,
      filters: effectiveFilters,
      clearError: true,
    );

    try {
      final profiles = await _repo.fetchDiscover(effectiveFilters);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        profiles: profiles,
        currentIndex: 0,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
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
        errorMessage: 'Impossible de charger les profils compatibles.',
        errorTick: state.errorTick + 1,
      );
    }
  }

  Future<void> updateFilters(DiscoverFilters filters) async {
    state = state.copyWith(filters: filters);
    await loadDiscover(includeSwiped: filters.includeSwiped);
  }

  Future<void> resetFilters() async {
    const reset = DiscoverFilters.initial(includeSwiped: true);
    state = state.copyWith(filters: reset);
    await loadDiscover(includeSwiped: true);
  }

  void toggleVoiceFirstMode(bool enabled) {
    state = state.copyWith(
      voiceFirstMode: enabled,
      infoMessage: enabled
          ? 'Mode Coup de Foudre Vocal activé : la voix précède le visage.'
          : 'Affichage classique des portraits rétabli.',
      infoTick: state.infoTick + 1,
    );
  }

  Future<SwipeResult?> swipe(String action, {String? reactionNote}) async {
    final profile = state.currentProfile;
    if (profile == null || state.isSwiping) {
      return null;
    }

    await stopVoicePlayback();
    if (!ref.mounted) {
      return null;
    }

    state = state.copyWith(isSwiping: true, clearError: true);

    try {
      final result = await _repo.swipe(
        targetId: profile.id,
        action: action,
        reactionNote: reactionNote,
      );
      if (!ref.mounted) {
        return null;
      }

      _syncCaurisBalance(result.caurisBalance);

      final nextIndex =
          (state.currentIndex + 1).clamp(0, state.profiles.length);

      String? toast;
      if (result.isMatch && result.match != null) {
        toast = null;
      } else if (action == 'pass') {
        toast = '${profile.name} passé(e)';
      } else if (action == 'super_like') {
        toast = 'Super Coup de Cœur envoyé à ${profile.name}';
      } else if (reactionNote != null && reactionNote.trim().isNotEmpty) {
        toast = 'Like + réaction envoyés à ${profile.name}';
      }

      state = state.copyWith(
        isSwiping: false,
        currentIndex: nextIndex,
        pendingMatch: result.isMatch ? result.match : null,
        infoMessage: toast,
        infoTick: toast != null ? state.infoTick + 1 : state.infoTick,
      );
      return result;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSwiping: false,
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
        isSwiping: false,
        errorMessage: 'Impossible d’enregistrer cette action.',
        errorTick: state.errorTick + 1,
      );
      return null;
    }
  }

  Future<RewindResult?> rewindLastPass() async {
    if (state.isRewinding) {
      return null;
    }

    await stopVoicePlayback();
    if (!ref.mounted) {
      return null;
    }

    state = state.copyWith(isRewinding: true, clearError: true);

    try {
      final result = await _repo.rewindLastPass();
      if (!ref.mounted) {
        return null;
      }

      _syncCaurisBalance(result.caurisBalance);

      final restored = result.restoredProfile;
      if (restored == null) {
        state = state.copyWith(
          isRewinding: false,
          errorMessage: 'Aucun profil passé récemment.',
          errorTick: state.errorTick + 1,
        );
        return result;
      }

      final updatedList = <PublicProfile>[...state.profiles];
      final existingIdx = updatedList.indexWhere((p) => p.id == restored.id);
      var targetIdx = state.currentIndex.clamp(0, updatedList.length);
      if (existingIdx != -1) {
        updatedList.removeAt(existingIdx);
        if (existingIdx < targetIdx) {
          targetIdx = (targetIdx - 1).clamp(0, updatedList.length);
        } else {
          targetIdx = targetIdx.clamp(0, updatedList.length);
        }
      }
      updatedList.insert(targetIdx, restored);

      state = state.copyWith(
        isRewinding: false,
        profiles: updatedList,
        currentIndex: targetIdx,
        infoMessage: '${restored.name} restauré(e) dans le deck.',
        infoTick: state.infoTick + 1,
      );
      return result;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isRewinding: false,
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
        isRewinding: false,
        errorMessage: 'Impossible de revenir sur le dernier profil.',
        errorTick: state.errorTick + 1,
      );
      return null;
    }
  }

  void removeProfileById(String targetId) {
    final idx = state.profiles.indexWhere((p) => p.id == targetId);
    if (idx == -1) {
      return;
    }
    final updated = <PublicProfile>[...state.profiles]..removeAt(idx);
    var nextIndex = state.currentIndex;
    if (idx < nextIndex) {
      nextIndex = (nextIndex - 1).clamp(0, updated.length);
    } else if (nextIndex > updated.length) {
      nextIndex = updated.length;
    }
    if (idx == state.currentIndex) {
      unawaited(stopVoicePlayback());
    }
    state = state.copyWith(profiles: updated, currentIndex: nextIndex);
  }

  void clearPendingMatch() {
    if (state.pendingMatch != null) {
      state = state.copyWith(clearPendingMatch: true);
    }
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearInfo: true);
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

final discoverControllerProvider =
    NotifierProvider<DiscoverController, DiscoverState>(
  DiscoverController.new,
);
