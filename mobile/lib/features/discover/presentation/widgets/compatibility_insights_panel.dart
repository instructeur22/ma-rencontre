import 'package:flutter/material.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../data/discover_models.dart';

class CompatibilityInsightsPanel extends StatelessWidget {
  const CompatibilityInsightsPanel({
    super.key,
    required this.profile,
    required this.onReact,
    this.onOpenDirectDm,
  });

  final PublicProfile profile;
  final void Function(String quotedText, String suggestedReply) onReact;
  final void Function(PublicProfile profile, String? presetText)?
      onOpenDirectDm;

  @override
  Widget build(BuildContext context) {
    final compat = profile.compatibility ?? const CompatibilityInfo();
    final score = compat.score;
    final breakdown = compat.breakdown;
    final reasons = compat.reasons.take(3).toList(growable: false);
    final quiz = profile.vraiBabi;
    final tb = profile.trustBreakdown;

    final dish = (quiz['dish'] ?? '').trim();
    final music = (quiz['music'] ?? '').trim();
    final outing = (quiz['outing'] ?? '').trim();
    final vision = (quiz['family_vision'] ?? '').trim();

    final trustChips = <String>[
      if (tb.verified225 > 0) 'Selfie 225 ✓',
      if (tb.phoneVerified > 0) 'Tél +225/Intl ✓',
      if (tb.voiceBio > 0) 'Voix authentifiée ✓',
      if (tb.completeProfile > 0) 'Profil complet ✓',
    ];

    final icebreaker1 =
        'Salut ${profile.name} ! Votre profil à ${profile.commune} m\'a tout de suite parlé. On discute ?';
    final icebreaker2 =
        'Team ${dish.isNotEmpty ? dish : 'Abidjan'} ici aussi ! Quand est-ce qu\'on teste un bon spot Safe Date ?';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Pourquoi vous matchez ($score%)',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _CompatBarRow(
              label: 'Intention',
              value: breakdown.intention,
              max: 30,
            ),
            const SizedBox(height: 8),
            _CompatBarRow(
              label: 'Culture Babi',
              value: breakdown.culture,
              max: 32,
            ),
            const SizedBox(height: 8),
            _CompatBarRow(
              label: 'Intérêts',
              value: breakdown.interests,
              max: 12,
            ),
            const SizedBox(height: 8),
            _CompatBarRow(
              label: 'Zone 225',
              value: breakdown.geography,
              max: 8,
            ),
            if (reasons.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              ...reasons.map(
                (reason) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        '• ',
                        style: TextStyle(
                          color: AkwabaColors.terracotta,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          reason,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (compat.sharedQuizTraits.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: compat.sharedQuizTraits
                    .map(
                      (trait) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AkwabaColors.terracottaSoft,
                          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                        ),
                        child: Text(
                          trait.value,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AkwabaColors.terracottaDeep,
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
            const Divider(height: 24),
            Text(
              'BOUCLIER BABI • ${profile.trustScore}/100',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: AkwabaColors.inkMuted,
              ),
            ),
            const SizedBox(height: 8),
            if (trustChips.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: trustChips
                    .map(
                      (chip) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AkwabaColors.lagoonSoft,
                          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                        ),
                        child: Text(
                          chip,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AkwabaColors.lagoon,
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              )
            else
              Text(
                'Score Bouclier Babi : ${profile.trustScore}/100',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const Divider(height: 24),
            const Text(
              'ENVIE DU SOIR',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: AkwabaColors.inkMuted,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.auto_awesome_outlined,
                  size: 16,
                  color: AkwabaColors.terracotta,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    formatMoodLabel(profile.tonightMood),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AkwabaColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            if (profile.secretPrompt.trim().isNotEmpty) ...<Widget>[
              const Divider(height: 24),
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'CE QUI ME FAIT CRAQUER',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: AkwabaColors.inkMuted,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('insights_react_secret_button'),
                    onPressed: () => onReact(
                      profile.secretPrompt,
                      'Ton secret m\'a fait sourire ! ${profile.name}, on en parle ?',
                    ),
                    child: const Text('Réagir'),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AkwabaColors.warm,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(color: AkwabaColors.border),
                ),
                child: Text(
                  '"${profile.secretPrompt}"',
                  style: const TextStyle(
                    fontStyle: FontStyle.italic,
                    color: AkwabaColors.ink,
                  ),
                ),
              ),
            ],
            const Divider(height: 24),
            const Text(
              'PROFIL VRAI BABI (CLIQUEZ POUR RÉAGIR)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: AkwabaColors.inkMuted,
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final cellWidth = (constraints.maxWidth - 8) / 2;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _QuizReactCell(
                      key: const Key('quiz_react_dish'),
                      width: cellWidth,
                      title: 'Plat',
                      value: dish.isNotEmpty ? dish : 'À découvrir',
                      onTap: () => onReact(
                        dish.isNotEmpty ? dish : 'Attiéké',
                        'Team ${dish.isNotEmpty ? dish : 'Attiéké'} aussi ! Tu as une bonne adresse à Abidjan ?',
                      ),
                    ),
                    _QuizReactCell(
                      key: const Key('quiz_react_music'),
                      width: cellWidth,
                      title: 'Musique',
                      value: music.isNotEmpty ? music : 'À découvrir',
                      onTap: () => onReact(
                        music.isNotEmpty ? music : 'Zouglou',
                        'Ta bande-son ${music.isNotEmpty ? music : 'Zouglou'} valide tout sur le pont HKB !',
                      ),
                    ),
                    _QuizReactCell(
                      key: const Key('quiz_react_outing'),
                      width: cellWidth,
                      title: 'Sortie',
                      value: outing.isNotEmpty ? outing : 'À découvrir',
                      onTap: () => onReact(
                        outing.isNotEmpty ? outing : 'Cocody',
                        'Totalement partant(e) pour : ${outing.isNotEmpty ? outing : 'un Safe Date'} !',
                      ),
                    ),
                    _QuizReactCell(
                      key: const Key('quiz_react_vision'),
                      width: cellWidth,
                      title: 'Vision',
                      value: vision.isNotEmpty ? vision : 'À découvrir',
                      onTap: () => onReact(
                        vision.isNotEmpty ? vision : 'Complices',
                        'J\'aime beaucoup ta vision (${vision.isNotEmpty ? vision : 'Complices'}).',
                      ),
                    ),
                  ],
                );
              },
            ),
            const Divider(height: 24),
            const Text(
              'DM DIRECT AVANT MATCH (100 CAURIS)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: AkwabaColors.inkMuted,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('insights_quick_dm_1'),
              onPressed: onOpenDirectDm == null
                  ? null
                  : () => onOpenDirectDm!(profile, icebreaker1),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              child: Text(
                '"Salut ${profile.name} ! Votre profil à ${profile.commune} m\'a parlé..."',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('insights_quick_dm_2'),
              onPressed: onOpenDirectDm == null
                  ? null
                  : () => onOpenDirectDm!(profile, icebreaker2),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              child: Text(
                '"Team ${dish.isNotEmpty ? dish : 'Abidjan'} ici aussi ! On teste un spot Safe Date ?"',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompatBarRow extends StatelessWidget {
  const _CompatBarRow({
    required this.label,
    required this.value,
    required this.max,
  });

  final String label;
  final int value;
  final int max;

  @override
  Widget build(BuildContext context) {
    final pct = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Row(
      children: <Widget>[
        SizedBox(
          width: 86,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AkwabaColors.inkSoft,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AkwabaRadii.pill),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 7,
              backgroundColor: AkwabaColors.warm,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AkwabaColors.terracotta,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 42,
          child: Text(
            '$value/$max',
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AkwabaColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuizReactCell extends StatelessWidget {
  const _QuizReactCell({
    super.key,
    required this.width,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final double width;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: AkwabaColors.surfaceTinted,
        borderRadius: BorderRadius.circular(AkwabaRadii.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AkwabaRadii.sm),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AkwabaRadii.sm),
              border: Border.all(color: AkwabaColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AkwabaColors.terracotta,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AkwabaColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
