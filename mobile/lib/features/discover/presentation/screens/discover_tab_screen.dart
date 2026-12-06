import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../auth/data/auth_models.dart';
import '../../../safety/presentation/widgets/safety_sheet_helper.dart';
import '../../application/discover_controller.dart';
import '../../data/discover_models.dart';
import '../widgets/compatibility_insights_panel.dart';
import '../widgets/discover_card_stack.dart';
import '../widgets/discover_filters_sheet.dart';
import '../widgets/match_celebration_dialog.dart';
import '../widgets/reaction_note_modal.dart';
import 'profile_detail_screen.dart';

class DiscoverTabScreen extends ConsumerStatefulWidget {
  const DiscoverTabScreen({
    super.key,
    this.onOpenChat,
    this.onOpenDirectDm,
    this.onInsufficientCauris,
    this.onOpenPassport,
    this.onProfileBlocked,
  });

  final void Function(String matchId)? onOpenChat;
  final void Function(PublicProfile profile, String? presetText)?
      onOpenDirectDm;
  final VoidCallback? onInsufficientCauris;
  final VoidCallback? onOpenPassport;
  final void Function(String profileId)? onProfileBlocked;

  @override
  ConsumerState<DiscoverTabScreen> createState() => _DiscoverTabScreenState();
}

class _DiscoverTabScreenState extends ConsumerState<DiscoverTabScreen> {
  Future<void> _openFilters(DiscoverState state, AppMeta meta) async {
    final updated = await showDiscoverFiltersSheet(
      context,
      initialFilters: state.filters,
      meta: meta,
    );
    if (updated != null && mounted) {
      await ref.read(discoverControllerProvider.notifier).updateFilters(updated);
    }
  }

  Future<void> _openProfileDetail(PublicProfile profile) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProfileDetailScreen(
          profileId: profile.id,
          initialProfile: profile,
          onOpenChat: widget.onOpenChat,
          onOpenDirectDm: widget.onOpenDirectDm,
          onInsufficientCauris: widget.onInsufficientCauris,
          onProfileBlocked: widget.onProfileBlocked,
        ),
      ),
    );
  }

  Future<void> _handleSafety(PublicProfile profile) async {
    final blockedOrReported = await SafetySheetHelper.showReportBlockSheet(
      context,
      targetId: profile.id,
      targetName: profile.name,
    );
    if (blockedOrReported == true && mounted) {
      ref.read(discoverControllerProvider.notifier).removeProfileById(profile.id);
      widget.onProfileBlocked?.call(profile.id);
    }
  }

  Future<void> _handleReaction(
    PublicProfile profile,
    String quotedText,
    String suggestedReply,
  ) async {
    final note = await showReactionNoteModal(
      context,
      profile: profile,
      quotedText: quotedText,
      suggestedReply: suggestedReply,
    );
    if (note != null && note.trim().isNotEmpty && mounted) {
      await ref
          .read(discoverControllerProvider.notifier)
          .swipe('like', reactionNote: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(
      discoverControllerProvider.select((s) => s.infoTick),
      (previous, next) {
        if (next != previous && mounted) {
          final msg = ref.read(discoverControllerProvider).infoMessage;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(content: Text(msg)));
          }
        }
      },
    );

    ref.listen<int>(
      discoverControllerProvider.select((s) => s.errorTick),
      (previous, next) {
        if (next != previous && mounted) {
          final msg = ref.read(discoverControllerProvider).errorMessage;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(content: Text(msg)));
          }
        }
      },
    );

    ref.listen<int>(
      discoverControllerProvider.select((s) => s.insufficientCaurisTick),
      (previous, next) {
        if (next != previous && mounted) {
          widget.onInsufficientCauris?.call();
        }
      },
    );

    ref.listen<MatchModel?>(
      discoverControllerProvider.select((s) => s.pendingMatch),
      (previous, next) {
        if (next != null && next != previous && mounted) {
          final authUser = ref.read(authControllerProvider).user;
          final appConfig = ref.read(appConfigProvider);
          ref.read(discoverControllerProvider.notifier).clearPendingMatch();
          showMatchCelebrationDialog(
            context,
            match: next,
            currentUserAvatarUrl: authUser?.avatarUrl,
            currentUserName: authUser?.name ?? 'Vous',
            appConfig: appConfig,
            onOpenChat: widget.onOpenChat,
          );
        }
      },
    );

    final state = ref.watch(discoverControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final controller = ref.read(discoverControllerProvider.notifier);
    final current = state.currentProfile;
    final next = state.nextProfile;
    final user = authState.user;

    return RefreshIndicator(
      onRefresh: () => controller.loadDiscover(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _DiscoverHeaderPanel(
              state: state,
              user: user,
              onOpenFilters: () => _openFilters(state, authState.meta),
              onResetFilters: controller.resetFilters,
              onToggleVoiceFirst: controller.toggleVoiceFirstMode,
              onOpenPassport: widget.onOpenPassport,
              onRewind: controller.rewindLastPass,
            ),
            const SizedBox(height: 16),
            if (state.isLoading && state.profiles.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (current == null)
              _EmptyDeckCard(
                onReexplore: () => controller.loadDiscover(includeSwiped: true),
              )
            else ...<Widget>[
              DiscoverCardStack(
                profile: current,
                nextProfile: next,
                isVoiceMasked: state.isProfileVoiceMasked(current),
                isNextVoiceMasked:
                    next != null && state.isProfileVoiceMasked(next),
                isBusy: state.isSwiping,
                onSwipe: (action) => controller.swipe(action),
                onOpenDetail: () => _openProfileDetail(current),
                onOpenSafety: () => _handleSafety(current),
                onOpenDirectDm: widget.onOpenDirectDm,
              ),
              const SizedBox(height: 16),
              CompatibilityInsightsPanel(
                profile: current,
                onReact: (quoted, suggested) =>
                    _handleReaction(current, quoted, suggested),
                onOpenDirectDm: widget.onOpenDirectDm,
              ),
            ],
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class _DiscoverHeaderPanel extends StatelessWidget {
  const _DiscoverHeaderPanel({
    required this.state,
    required this.user,
    required this.onOpenFilters,
    required this.onResetFilters,
    required this.onToggleVoiceFirst,
    required this.onOpenPassport,
    required this.onRewind,
  });

  final DiscoverState state;
  final UserSelf? user;
  final VoidCallback onOpenFilters;
  final VoidCallback onResetFilters;
  final ValueChanged<bool> onToggleVoiceFirst;
  final VoidCallback? onOpenPassport;
  final VoidCallback onRewind;

  String _passportSubtitle(UserSelf? user) {
    if (user != null &&
        user.passportActive &&
        user.passportTargetCity.trim().isNotEmpty) {
      final datesTxt = user.passportArrivalDate.trim().isNotEmpty
          ? '${user.passportArrivalDate}${user.passportDepartureDate.trim().isNotEmpty ? ' → ${user.passportDepartureDate}' : ''}'
          : 'Dates flexibles';
      return 'Actif vers ${user.passportTargetCity} ($datesTxt)';
    }
    return 'Indiquez vos dates de venue à Abidjan pour matcher avant le vol.';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const Key('discover_open_filters_button'),
                  onPressed: onOpenFilters,
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(
                    state.filters.hasActiveFilters
                        ? 'Filtres 225 & Diaspora • Actifs'
                        : 'Filtres 225 & Diaspora',
                  ),
                ),
                TextButton(
                  key: const Key('discover_reset_filters_button'),
                  onPressed: onResetFilters,
                  child: const Text('Tout voir'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AkwabaColors.onlinePulse,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${state.remainingCount} profils compatibles',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.ink,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AkwabaColors.surfaceTinted,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                border: Border.all(color: AkwabaColors.border),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Coup de Foudre Vocal',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AkwabaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Voile la photo jusqu\'à 1,5 s d\'écoute de sa vraie voix.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const Key('toggle_voice_first_switch'),
                    value: state.voiceFirstMode,
                    onChanged: onToggleVoiceFirst,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AkwabaColors.warm,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.flight_takeoff_rounded,
                        size: 16,
                        color: AkwabaColors.terracotta,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Passeport Babi',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AkwabaColors.ink,
                          ),
                        ),
                      ),
                      TextButton(
                        key: const Key('discover_open_passport_button'),
                        onPressed: onOpenPassport,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('Configurer'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _passportSubtitle(user),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('discover_rewind_button'),
              onPressed: state.isRewinding ? null : onRewind,
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: Text(
                state.isRewinding
                    ? 'Restauration...'
                    : 'Revenir sur le dernier profil',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyDeckCard extends StatelessWidget {
  const _EmptyDeckCard({required this.onReexplore});

  final VoidCallback onReexplore;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.explore_outlined,
              size: 46,
              color: AkwabaColors.terracotta,
            ),
            const SizedBox(height: 12),
            Text(
              'Vous avez fait le tour de cette sélection',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Élargissez la commune ou réexplorez tous les profils disponibles.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('discover_reexplore_button'),
              onPressed: onReexplore,
              child: const Text('Réexplorer les profils'),
            ),
          ],
        ),
      ),
    );
  }
}
