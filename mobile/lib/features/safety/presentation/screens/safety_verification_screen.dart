import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/trust_badge.dart';
import '../../../auth/application/auth_controller.dart';
import '../../application/safety_controller.dart';
import '../../data/safety_models.dart';
import '../widgets/safety_selfie_card.dart';

class SafetyVerificationScreen extends ConsumerStatefulWidget {
  const SafetyVerificationScreen({super.key});

  @override
  ConsumerState<SafetyVerificationScreen> createState() =>
      _SafetyVerificationScreenState();
}

class _SafetyVerificationScreenState
    extends ConsumerState<SafetyVerificationScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(safetyControllerProvider.notifier).loadChallenge(silent: false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final safetyState = ref.watch(safetyControllerProvider);
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final challengeResp = safetyState.challengeResponse;
    final trustScore = challengeResp?.trustScore ?? user?.trustScore ?? 40;
    final verified225 =
        challengeResp?.verified225 ?? user?.verified225 ?? false;
    final breakdown =
        challengeResp?.breakdown ?? user?.trustBreakdown ?? const TrustBreakdown();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bouclier Babi • Selfie 225'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: safetyState.isLoadingChallenge
                ? null
                : () => ref
                    .read(safetyControllerProvider.notifier)
                    .loadChallenge(silent: false),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Score de Confiance Bouclier Babi',
                          style: Theme.of(context).textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$trustScore/100',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AkwabaColors.lagoon,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TrustBadge(
                    verified225: verified225,
                    trustScore: trustScore,
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                    child: LinearProgressIndicator(
                      value: (trustScore / 100).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: AkwabaColors.warm,
                      color: AkwabaColors.lagoon,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _BreakdownGrid(breakdown: breakdown),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const SafetySelfieCard(embedded: false),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AkwabaColors.surfaceTinted,
              borderRadius: BorderRadius.circular(AkwabaRadii.md),
              border: Border.all(color: AkwabaColors.border),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.lock_outline, size: 18, color: AkwabaColors.inkSoft),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Votre selfie est conservé dans un espace privé Bouclier Babi (Loi ARTCI 2013-450 & RGPD) et n’est jamais affiché sur votre profil public.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AkwabaColors.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownGrid extends StatelessWidget {
  const _BreakdownGrid({required this.breakdown});

  final TrustBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final items = <(String, int)>[
      ('Base', breakdown.base),
      ('WhatsApp', breakdown.phoneVerified),
      ('Selfie 225', breakdown.verified225),
      ('Voix', breakdown.voiceBio),
      ('Profil', breakdown.completeProfile),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items.map((entry) {
        final active = entry.$2 > 0;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active ? AkwabaColors.lagoonSoft : AkwabaColors.warm,
            borderRadius: BorderRadius.circular(AkwabaRadii.pill),
            border: Border.all(
              color: active
                  ? AkwabaColors.lagoon.withValues(alpha: 0.3)
                  : AkwabaColors.border,
            ),
          ),
          child: Text(
            '${entry.$1} +${entry.$2}${active ? ' ✓' : ''}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: active ? AkwabaColors.lagoon : AkwabaColors.inkSoft,
            ),
          ),
        );
      }).toList(growable: false),
    );
  }
}
