import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/trust_badge.dart';
import '../../../voice/presentation/widgets/voice_player_widget.dart';
import '../../data/discover_models.dart';
import 'discover_avatar_image.dart';

class DiscoverCardStack extends ConsumerStatefulWidget {
  const DiscoverCardStack({
    super.key,
    required this.profile,
    this.nextProfile,
    required this.isVoiceMasked,
    this.isNextVoiceMasked = false,
    required this.isBusy,
    required this.onSwipe,
    required this.onOpenDetail,
    required this.onOpenSafety,
    this.onOpenDirectDm,
  });

  final PublicProfile profile;
  final PublicProfile? nextProfile;
  final bool isVoiceMasked;
  final bool isNextVoiceMasked;
  final bool isBusy;
  final void Function(String action) onSwipe;
  final VoidCallback onOpenDetail;
  final VoidCallback onOpenSafety;
  final void Function(PublicProfile profile, String? presetText)?
      onOpenDirectDm;

  @override
  ConsumerState<DiscoverCardStack> createState() => _DiscoverCardStackState();
}

class _DiscoverCardStackState extends ConsumerState<DiscoverCardStack> {
  Offset _dragOffset = Offset.zero;

  @override
  void didUpdateWidget(covariant DiscoverCardStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id) {
      _dragOffset = Offset.zero;
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (widget.isBusy) {
      return;
    }
    setState(() {
      _dragOffset += details.delta;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (widget.isBusy) {
      setState(() => _dragOffset = Offset.zero);
      return;
    }
    final dx = _dragOffset.dx;
    final dy = _dragOffset.dy;
    final vx = details.velocity.pixelsPerSecond.dx;

    if (dx > 95 || (dx > 45 && vx > 350)) {
      setState(() => _dragOffset = Offset.zero);
      widget.onSwipe('like');
    } else if (dx < -95 || (dx < -45 && vx < -350)) {
      setState(() => _dragOffset = Offset.zero);
      widget.onSwipe('pass');
    } else if (dy < -85 && dx.abs() < 80) {
      setState(() => _dragOffset = Offset.zero);
      widget.onSwipe('super_like');
    } else {
      setState(() => _dragOffset = Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = ref.watch(appConfigProvider);
    final p = widget.profile;
    final nextP = widget.nextProfile;
    final dx = _dragOffset.dx;
    final dy = _dragOffset.dy;
    final isUpward = dy < -28 && dx.abs() < 70;
    final likeOpacity = !isUpward && dx > 12 ? (dx / 95).clamp(0.0, 1.0) : 0.0;
    final passOpacity = !isUpward && dx < -12 ? (-dx / 95).clamp(0.0, 1.0) : 0.0;
    final superOpacity = isUpward ? (-dy / 85).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: 472,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              if (nextP != null)
                Positioned.fill(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: Transform.scale(
                    scale: 0.96,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AkwabaRadii.lg),
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          DiscoverAvatarImage(
                            resolvedUrl:
                                appConfig.resolveMediaUrl(nextP.avatarUrl),
                            name: nextP.name,
                            blurred: widget.isNextVoiceMasked,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Color(0x331F1510),
                                  Color(0xB81F1510),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: Transform.translate(
                  offset: Offset(dx, dy * 0.45),
                  child: Transform.rotate(
                    angle: (dx * 0.0012).clamp(-0.22, 0.22),
                    child: GestureDetector(
                      key: Key('discover_active_card_${p.id}'),
                      onTap: widget.onOpenDetail,
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AkwabaRadii.lg),
                        child: Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            DiscoverAvatarImage(
                              resolvedUrl:
                                  appConfig.resolveMediaUrl(p.avatarUrl),
                              name: p.name,
                              blurred: widget.isVoiceMasked,
                              blurSigma: 20,
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: <double>[0.0, 0.38, 1.0],
                                  colors: <Color>[
                                    Color(0x4D1F1510),
                                    Color(0x141F1510),
                                    Color(0xE61F1510),
                                  ],
                                ),
                              ),
                            ),
                            if (likeOpacity > 0.02)
                              Positioned(
                                top: 56,
                                left: 20,
                                child: Opacity(
                                  opacity: likeOpacity,
                                  child: const _SwipeStamp(
                                    label: "J'AIME",
                                    color: AkwabaColors.lagoon,
                                  ),
                                ),
                              ),
                            if (passOpacity > 0.02)
                              Positioned(
                                top: 56,
                                right: 20,
                                child: Opacity(
                                  opacity: passOpacity,
                                  child: const _SwipeStamp(
                                    label: 'PASSER',
                                    color: AkwabaColors.danger,
                                  ),
                                ),
                              ),
                            if (superOpacity > 0.02)
                              Positioned(
                                bottom: 180,
                                left: 24,
                                right: 24,
                                child: Center(
                                  child: Opacity(
                                    opacity: superOpacity,
                                    child: const _SwipeStamp(
                                      label: 'COUP DE CŒUR',
                                      color: AkwabaColors.gold,
                                    ),
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: TrustBadge(
                                            verified225: p.verified225,
                                            trustScore: p.trustScore,
                                            onlineStatus: p.onlineStatus,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AkwabaColors.terracotta,
                                          borderRadius: BorderRadius.circular(
                                            AkwabaRadii.pill,
                                          ),
                                        ),
                                        child: Text(
                                          '${p.compatibilityScore}% Alchimie',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        key: Key('discover_safety_${p.id}'),
                                        onPressed: widget.onOpenSafety,
                                        icon: const Icon(
                                          Icons.shield_outlined,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                        tooltip: 'Signaler ou bloquer',
                                        constraints: const BoxConstraints(
                                          minWidth: 34,
                                          minHeight: 34,
                                        ),
                                        padding: EdgeInsets.zero,
                                      ),
                                    ],
                                  ),
                                  if (widget.isVoiceMasked) ...<Widget>[
                                    const SizedBox(height: 10),
                                    Center(
                                      child: Container(
                                        key: const Key('voice_mystery_pill'),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xCC1F1510),
                                          borderRadius: BorderRadius.circular(
                                            AkwabaRadii.pill,
                                          ),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.25),
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              Icons.mic_rounded,
                                              size: 16,
                                              color: Color(0xFFF6C36B),
                                            ),
                                            SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                'Coup de Foudre Vocal : écoutez 1,5 s pour révéler la photo',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.bottomLeft,
                                      child: SingleChildScrollView(
                                        physics: const ClampingScrollPhysics(),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: <Widget>[
                                            Row(
                                              children: <Widget>[
                                                Expanded(
                                                  child: Text(
                                                    '${p.name}, ${p.age}',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 24,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                TextButton.icon(
                                                  key: Key(
                                                    'discover_detail_btn_${p.id}',
                                                  ),
                                                  onPressed:
                                                      widget.onOpenDetail,
                                                  style: TextButton.styleFrom(
                                                    foregroundColor:
                                                        Colors.white,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.info_outline_rounded,
                                                    size: 16,
                                                  ),
                                                  label: const Text('Profil'),
                                                ),
                                              ],
                                            ),
                                            Text(
                                              '${p.commune} • ${p.profession.isNotEmpty ? p.profession : p.city}'
                                              '${p.passportActive && p.passportTargetCity.isNotEmpty ? ' • Passeport vers ${p.passportTargetCity}' : ''}',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.9),
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            if (p.intention.isNotEmpty) ...<
                                                Widget>[
                                              const SizedBox(height: 6),
                                              Align(
                                                alignment: Alignment.centerLeft,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withValues(
                                                            alpha: 0.18),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      AkwabaRadii.pill,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    p.intention,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                            if (p.bio.isNotEmpty) ...<Widget>[
                                              const SizedBox(height: 6),
                                              Text(
                                                p.bio,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.88),
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                            if (p.voiceNoteUrl
                                                .trim()
                                                .isNotEmpty) ...<Widget>[
                                              const SizedBox(height: 8),
                                              VoicePlayerWidget(
                                                trackId: p.id,
                                                voiceUrl: p.voiceNoteUrl,
                                                durationSec:
                                                    p.voiceDurationSec,
                                                label: 'Voix de ${p.name}',
                                                lightMode: false,
                                              ),
                                            ],
                                            if (p.tags.isNotEmpty) ...<Widget>[
                                              const SizedBox(height: 8),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: p.tags
                                                    .take(4)
                                                    .map(
                                                      (tag) => Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 8,
                                                          vertical: 3,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: Colors.black
                                                              .withValues(
                                                            alpha: 0.35,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                            AkwabaRadii.pill,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          '#$tag',
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                    )
                                                    .toList(growable: false),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: <Widget>[
            _ActionCircleButton(
              key: const Key('btn_swipe_pass'),
              icon: Icons.close_rounded,
              tooltip: 'Passer',
              color: AkwabaColors.danger,
              backgroundColor: AkwabaColors.surface,
              onPressed: widget.isBusy ? null : () => widget.onSwipe('pass'),
            ),
            FilledButton.tonalIcon(
              key: const Key('btn_open_dm'),
              onPressed: widget.isBusy || widget.onOpenDirectDm == null
                  ? null
                  : () => widget.onOpenDirectDm!(p, null),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
              label: const Text('DM Direct'),
            ),
            _ActionCircleButton(
              key: const Key('btn_swipe_super'),
              icon: Icons.auto_awesome_rounded,
              tooltip: 'Super Coup de Cœur',
              color: AkwabaColors.gold,
              backgroundColor: AkwabaColors.goldSoft,
              onPressed:
                  widget.isBusy ? null : () => widget.onSwipe('super_like'),
            ),
            _ActionCircleButton(
              key: const Key('btn_swipe_like'),
              icon: Icons.favorite_rounded,
              tooltip: 'Aimer',
              color: Colors.white,
              backgroundColor: AkwabaColors.terracotta,
              onPressed: widget.isBusy ? null : () => widget.onSwipe('like'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SwipeStamp extends StatelessWidget {
  const _SwipeStamp({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(AkwabaRadii.sm),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
          fontSize: 15,
        ),
      ),
    );
  }
}

class _ActionCircleButton extends StatelessWidget {
  const _ActionCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.backgroundColor,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final Color backgroundColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: backgroundColor,
          shape: CircleBorder(
            side: BorderSide(color: AkwabaColors.border),
          ),
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(icon, color: color, size: 24),
            ),
          ),
        ),
      ),
    );
  }
}
