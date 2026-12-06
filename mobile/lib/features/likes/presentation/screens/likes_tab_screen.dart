import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../discover/application/discover_controller.dart';
import '../../../discover/data/discover_models.dart';
import '../../../discover/presentation/screens/profile_detail_screen.dart';
import '../../../discover/presentation/widgets/match_celebration_dialog.dart';
import '../../../safety/presentation/widgets/safety_sheet_helper.dart';
import '../../application/likes_controller.dart';
import '../widgets/admirer_card.dart';
import '../widgets/match_card.dart';

class LikesTabScreen extends ConsumerStatefulWidget {
  const LikesTabScreen({
    super.key,
    this.onOpenChat,
    this.onInsufficientCauris,
    this.onGoToDiscover,
    this.onOpenDirectDm,
  });

  final void Function(String matchId)? onOpenChat;
  final VoidCallback? onInsufficientCauris;
  final VoidCallback? onGoToDiscover;
  final void Function(PublicProfile profile, String? presetText)?
      onOpenDirectDm;

  @override
  ConsumerState<LikesTabScreen> createState() => _LikesTabScreenState();
}

class _LikesTabScreenState extends ConsumerState<LikesTabScreen> {
  int _selectedSegment = 0;

  Future<void> _openProfileDetail(PublicProfile profile) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProfileDetailScreen(
          profileId: profile.id,
          initialProfile: profile,
          onOpenChat: widget.onOpenChat,
          onOpenDirectDm: widget.onOpenDirectDm,
          onInsufficientCauris: widget.onInsufficientCauris,
          onProfileBlocked: (blockedId) {
            ref.read(likesControllerProvider.notifier).removeUserById(blockedId);
          },
        ),
      ),
    );
  }

  Future<void> _handleSafety(PublicProfile partner) async {
    final blockedOrReported = await SafetySheetHelper.showReportBlockSheet(
      context,
      targetId: partner.id,
      targetName: partner.name,
    );
    if (blockedOrReported == true && mounted) {
      ref.read(likesControllerProvider.notifier).removeUserById(partner.id);
      ref.read(discoverControllerProvider.notifier).removeProfileById(partner.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(
      likesControllerProvider.select((s) => s.infoTick),
      (previous, next) {
        if (next != previous && mounted) {
          final msg = ref.read(likesControllerProvider).infoMessage;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(content: Text(msg)));
          }
        }
      },
    );

    ref.listen<int>(
      likesControllerProvider.select((s) => s.wsMatchToastTick),
      (previous, next) {
        if (next != previous && mounted) {
          final msg = ref.read(likesControllerProvider).wsMatchToast;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(content: Text(msg)));
          }
        }
      },
    );

    ref.listen<int>(
      likesControllerProvider.select((s) => s.errorTick),
      (previous, next) {
        if (next != previous && mounted) {
          final msg = ref.read(likesControllerProvider).errorMessage;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(content: Text(msg)));
          }
        }
      },
    );

    ref.listen<int>(
      likesControllerProvider.select((s) => s.insufficientCaurisTick),
      (previous, next) {
        if (next != previous && mounted) {
          widget.onInsufficientCauris?.call();
        }
      },
    );

    ref.listen<MatchModel?>(
      likesControllerProvider.select((s) => s.pendingMatch),
      (previous, next) {
        if (next != null && next != previous && mounted) {
          final authUser = ref.read(authControllerProvider).user;
          final appConfig = ref.read(appConfigProvider);
          ref.read(likesControllerProvider.notifier).clearPendingMatch();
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

    final state = ref.watch(likesControllerProvider);
    final controller = ref.read(likesControllerProvider.notifier);
    final appConfig = ref.watch(appConfigProvider);

    return RefreshIndicator(
      onRefresh: () => controller.loadAll(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Admirateurs & Matchs Mutuels',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'La discussion après un match est 100 % gratuite sur AKWABA.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            _LikesSegmentedBar(
              selectedIndex: _selectedSegment,
              matchesCount: state.matches.length,
              admirersCount: state.admirers.length,
              onChanged: (idx) => setState(() => _selectedSegment = idx),
            ),
            const SizedBox(height: 16),
            if (state.isLoading &&
                state.matches.isEmpty &&
                state.admirers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_selectedSegment == 0)
              _buildMatchesList(context, state, appConfig)
            else
              _buildAdmirersList(context, state, controller, appConfig),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchesList(
    BuildContext context,
    LikesState state,
    AppConfig appConfig,
  ) {
    if (state.matches.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: <Widget>[
              const Icon(
                Icons.favorite_border_rounded,
                size: 40,
                color: AkwabaColors.terracotta,
              ),
              const SizedBox(height: 10),
              Text(
                'Aucun match pour le moment. Explorez le deck pour trouver votre alchimie !',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              if (widget.onGoToDiscover != null) ...<Widget>[
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('likes_go_to_discover_button'),
                  onPressed: widget.onGoToDiscover,
                  child: const Text('Découvrir des profils'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: state.matches
          .map(
            (match) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MatchCard(
                match: match,
                appConfig: appConfig,
                onTapCard: () => _openProfileDetail(match.partner),
                onOpenChat: () => widget.onOpenChat?.call(match.id),
                onOpenSafety: () => _handleSafety(match.partner),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _buildAdmirersList(
    BuildContext context,
    LikesState state,
    LikesController controller,
    AppConfig appConfig,
  ) {
    if (state.admirers.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: <Widget>[
              const Icon(
                Icons.auto_awesome_outlined,
                size: 40,
                color: AkwabaColors.gold,
              ),
              const SizedBox(height: 10),
              Text(
                'Tous vos admirateurs sont déjà dans vos matchs !',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: state.admirers
          .map(
            (admirer) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AdmirerCard(
                admirer: admirer,
                appConfig: appConfig,
                revealCostCauris: state.revealCostCauris,
                isBusy: state.isRevealingUserId == admirer.profile.id ||
                    state.isLikingBackUserId == admirer.profile.id,
                onReveal: () => controller.revealAdmirer(admirer.profile.id),
                onLikeBack: () => controller.likeBack(admirer.profile.id),
                onTapUnlockedCard: admirer.unlocked
                    ? () => _openProfileDetail(admirer.profile)
                    : null,
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _LikesSegmentedBar extends StatelessWidget {
  const _LikesSegmentedBar({
    required this.selectedIndex,
    required this.matchesCount,
    required this.admirersCount,
    required this.onChanged,
  });

  final int selectedIndex;
  final int matchesCount;
  final int admirersCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AkwabaColors.warm,
        borderRadius: BorderRadius.circular(AkwabaRadii.pill),
        border: Border.all(color: AkwabaColors.border),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentButton(
              key: const Key('likes_segment_matches'),
              label: 'Mes Matchs',
              count: matchesCount,
              selected: selectedIndex == 0,
              onTap: () => onChanged(0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              key: const Key('likes_segment_admirers'),
              label: 'Ils ont craqué pour moi',
              count: admirersCount,
              selected: selectedIndex == 1,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AkwabaColors.terracotta : Colors.transparent,
      borderRadius: BorderRadius.circular(AkwabaRadii.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AkwabaRadii.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AkwabaColors.inkSoft,
                  ),
                ),
                if (count > 0) ...<Widget>[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.24)
                          : AkwabaColors.surface,
                      borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : AkwabaColors.ink,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
