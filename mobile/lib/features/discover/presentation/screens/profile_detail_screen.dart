import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/trust_badge.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../safety/presentation/widgets/safety_sheet_helper.dart';
import '../../../voice/application/voice_player_controller.dart';
import '../../../voice/presentation/widgets/voice_player_widget.dart';
import '../../application/discover_controller.dart';
import '../../data/discover_models.dart';
import '../../data/discover_repository.dart';
import '../widgets/compatibility_insights_panel.dart';
import '../widgets/discover_avatar_image.dart';
import '../widgets/match_celebration_dialog.dart';
import '../widgets/reaction_note_modal.dart';

class ProfileDetailScreen extends ConsumerStatefulWidget {
  const ProfileDetailScreen({
    super.key,
    required this.profileId,
    this.initialProfile,
    this.onOpenChat,
    this.onOpenDirectDm,
    this.onInsufficientCauris,
    this.onProfileBlocked,
  });

  final String profileId;
  final PublicProfile? initialProfile;
  final void Function(String matchId)? onOpenChat;
  final void Function(PublicProfile profile, String? presetText)?
      onOpenDirectDm;
  final VoidCallback? onInsufficientCauris;
  final void Function(String profileId)? onProfileBlocked;

  @override
  ConsumerState<ProfileDetailScreen> createState() =>
      _ProfileDetailScreenState();
}

class _ProfileDetailScreenState extends ConsumerState<ProfileDetailScreen> {
  PublicProfile? _profile;
  bool _isLoading = true;
  bool _isSwiping = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile;
    Future.microtask(_loadDetail);
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await ref
          .read(discoverRepositoryProvider)
          .fetchProfileDetail(widget.profileId);
      if (!mounted) {
        return;
      }
      setState(() {
        _profile = result.profile;
        _isLoading = false;
        _errorMessage = null;
      });
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _profile = e.statusCode == 404 ? null : _profile;
        _isLoading = false;
        _errorMessage =
            e.statusCode == 404 ? 'Profil introuvable.' : e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = 'Impossible de charger ce profil.';
      });
    }
  }

  Future<void> _handleSwipe(String action, {String? reactionNote}) async {
    final profile = _profile;
    if (profile == null || _isSwiping) {
      return;
    }

    setState(() => _isSwiping = true);
    try {
      await ref.read(voicePlayerControllerProvider.notifier).stop();
    } catch (_) {
      // Ignore if player is idle/uninitialized.
    }

    try {
      final result = await ref.read(discoverRepositoryProvider).swipe(
            targetId: profile.id,
            action: action,
            reactionNote: reactionNote,
          );
      if (!mounted) {
        return;
      }
      if (result.caurisBalance != null) {
        final user = ref.read(authControllerProvider).user;
        if (user != null) {
          ref.read(authControllerProvider.notifier).updateUser(
                user.copyWith(caurisBalance: result.caurisBalance),
              );
        }
      }
      ref.read(discoverControllerProvider.notifier).removeProfileById(profile.id);
      setState(() => _isSwiping = false);

      if (result.isMatch && result.match != null) {
        final authUser = ref.read(authControllerProvider).user;
        await showMatchCelebrationDialog(
          context,
          match: result.match!,
          currentUserAvatarUrl: authUser?.avatarUrl,
          currentUserName: authUser?.name ?? 'Vous',
          appConfig: ref.read(appConfigProvider),
          onOpenChat: widget.onOpenChat,
        );
        if (mounted) {
          Navigator.of(context).pop();
        }
        return;
      }

      if (mounted) {
        final msg = switch (action) {
          'pass' => '${profile.name} passé(e)',
          'super_like' => 'Super Coup de Cœur envoyé à ${profile.name}',
          _ => reactionNote != null && reactionNote.trim().isNotEmpty
              ? 'Like + réaction envoyés à ${profile.name}'
              : 'Like envoyé à ${profile.name}',
        };
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isSwiping = false);
      if (e.isInsufficientCauris) {
        widget.onInsufficientCauris?.call();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _isSwiping = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’enregistrer cette action.')),
      );
    }
  }

  Future<void> _handleSafety() async {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    final blockedOrReported = await SafetySheetHelper.showReportBlockSheet(
      context,
      targetId: profile.id,
      targetName: profile.name,
    );
    if (blockedOrReported == true && mounted) {
      ref.read(discoverControllerProvider.notifier).removeProfileById(profile.id);
      widget.onProfileBlocked?.call(profile.id);
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _handleReaction(String quoted, String suggested) async {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    final note = await showReactionNoteModal(
      context,
      profile: profile,
      quotedText: quoted,
      suggestedReply: suggested,
    );
    if (note != null && note.trim().isNotEmpty && mounted) {
      await _handleSwipe('like', reactionNote: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final appConfig = ref.watch(appConfigProvider);
    final discoverState = ref.watch(discoverControllerProvider);
    final isVoiceMasked =
        profile != null && discoverState.isProfileVoiceMasked(profile);

    return Scaffold(
      appBar: AppBar(
        title: Text(profile != null ? '${profile.name}, ${profile.age}' : 'Profil'),
        actions: <Widget>[
          if (profile != null)
            IconButton(
              key: const Key('profile_detail_safety_button'),
              onPressed: _handleSafety,
              icon: const Icon(Icons.shield_outlined),
              tooltip: 'Signaler / Bloquer',
            ),
        ],
      ),
      body: _buildBody(context, profile, appConfig, isVoiceMasked),
    );
  }

  Widget _buildBody(
    BuildContext context,
    PublicProfile? profile,
    AppConfig appConfig,
    bool isVoiceMasked,
  ) {
    if (_isLoading && profile == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.person_off_outlined,
                size: 48,
                color: AkwabaColors.inkMuted,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage ?? 'Profil introuvable.',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Retour'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(AkwabaRadii.lg),
            child: SizedBox(
              height: 320,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  DiscoverAvatarImage(
                    resolvedUrl: appConfig.resolveMediaUrl(profile.avatarUrl),
                    name: profile.name,
                    blurred: isVoiceMasked,
                    blurSigma: 20,
                  ),
                  if (isVoiceMasked)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC1F1510),
                          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                        ),
                        child: const Text(
                          'Coup de Foudre Vocal : écoutez 1,5 s pour révéler la photo',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: TrustBadge(
                    verified225: profile.verified225,
                    trustScore: profile.trustScore,
                    onlineStatus: profile.onlineStatus,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AkwabaColors.terracottaSoft,
                  borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                ),
                child: Text(
                  '${profile.compatibilityScore}% Alchimie',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AkwabaColors.terracottaDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${profile.name}, ${profile.age}',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '${profile.commune} • ${profile.profession.isNotEmpty ? profile.profession : profile.city}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (profile.passportActive &&
              profile.passportTargetCity.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AkwabaColors.goldSoft,
                  borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                ),
                child: Text(
                  'Passeport vers ${profile.passportTargetCity}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AkwabaColors.ink,
                  ),
                ),
              ),
            ),
          ],
          if (profile.intention.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                label: Text(profile.intention),
                backgroundColor: AkwabaColors.warm,
              ),
            ),
          ],
          if (profile.bio.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              profile.bio,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
          if (profile.voiceNoteUrl.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            VoicePlayerWidget(
              trackId: profile.id,
              voiceUrl: profile.voiceNoteUrl,
              durationSec: profile.voiceDurationSec,
              label: 'Voix de ${profile.name}',
              lightMode: true,
            ),
          ],
          if (profile.tags.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: profile.tags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AkwabaColors.warm,
                        borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                      ),
                      child: Text(
                        '#$tag',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AkwabaColors.inkSoft,
                        ),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          const SizedBox(height: 16),
          CompatibilityInsightsPanel(
            profile: profile,
            onReact: _handleReaction,
            onOpenDirectDm: widget.onOpenDirectDm,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: <Widget>[
              OutlinedButton.icon(
                key: const Key('detail_pass_button'),
                onPressed: _isSwiping ? null : () => _handleSwipe('pass'),
                icon: const Icon(Icons.close_rounded, color: AkwabaColors.danger),
                label: const Text('Passer'),
              ),
              FilledButton.tonalIcon(
                key: const Key('detail_dm_button'),
                onPressed: _isSwiping || widget.onOpenDirectDm == null
                    ? null
                    : () => widget.onOpenDirectDm!(profile, null),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: const Text('DM Direct'),
              ),
              OutlinedButton.icon(
                key: const Key('detail_super_button'),
                onPressed: _isSwiping ? null : () => _handleSwipe('super_like'),
                icon: const Icon(Icons.auto_awesome_rounded, color: AkwabaColors.gold),
                label: const Text('Super Coup de Cœur'),
              ),
              FilledButton.icon(
                key: const Key('detail_like_button'),
                onPressed: _isSwiping ? null : () => _handleSwipe('like'),
                icon: const Icon(Icons.favorite_rounded),
                label: const Text('Aimer'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            key: const Key('detail_safety_text_button'),
            onPressed: _handleSafety,
            icon: const Icon(Icons.shield_outlined, color: AkwabaColors.danger),
            label: const Text(
              'Signaler / Bloquer',
              style: TextStyle(color: AkwabaColors.danger),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
