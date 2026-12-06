import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/legal_modal.dart';
import '../../../../core/widgets/trust_badge.dart';
import '../../application/auth_controller.dart';
import '../../data/auth_models.dart';

class ProfileM1PlaceholderScreen extends ConsumerWidget {
  const ProfileM1PlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.user;
    final appConfig = ref.watch(appConfigProvider);

    if (user == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final avatarUrl = appConfig.resolveMediaUrl(user.avatarUrl);
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: <Widget>[
                _UserAvatar(
                  name: user.name,
                  avatarUrl: avatarUrl,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${user.name}, ${user.age}',
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${user.commune} • ${user.city}',
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      TrustBadge(
                        verified225: user.verified225,
                        trustScore: user.trustScore,
                        onlineStatus: user.tonightAvailable,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Indice de confiance',
                      style: textTheme.titleMedium,
                    ),
                    Text(
                      '${user.trustScore}/100',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AkwabaColors.lagoon,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                  child: LinearProgressIndicator(
                    value: (user.trustScore / 100).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AkwabaColors.warm,
                    color: AkwabaColors.lagoon,
                  ),
                ),
                const SizedBox(height: 12),
                _TrustBreakdownWrap(breakdown: user.trustBreakdown),
                const SizedBox(height: 14),
                if (!user.phoneVerified)
                  FilledButton.icon(
                    key: const Key('profile_verify_whatsapp_button'),
                    onPressed: () {
                      context.push('/auth/otp', extra: user.phone);
                    },
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Vérifier mon WhatsApp (+15 pts)'),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AkwabaColors.lagoonSoft,
                      borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.check_circle_outline,
                          size: 18,
                          color: AkwabaColors.lagoon,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Numéro WhatsApp vérifié (${user.phone})',
                            style: const TextStyle(
                              color: AkwabaColors.lagoon,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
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
        const SizedBox(height: 14),
        if (user.referralCode.isNotEmpty)
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.card_giftcard_rounded,
                color: AkwabaColors.gold,
              ),
              title: const Text('Code parrainage AKWABA'),
              subtitle: Text(user.referralCode),
              trailing: IconButton(
                tooltip: 'Copier',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: user.referralCode),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Code parrain copié.')),
                    );
                  }
                },
              ),
            ),
          ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: <Widget>[
              ListTile(
                key: const Key('profile_legal_tile'),
                leading: const Icon(Icons.policy_outlined),
                title: const Text('CGU & Confidentialité (ARTCI / RGPD)'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showLegalModal(context),
              ),
              const Divider(height: 1),
              ListTile(
                key: const Key('profile_logout_tile'),
                leading: const Icon(
                  Icons.logout_rounded,
                  color: AkwabaColors.danger,
                ),
                title: const Text(
                  'Déconnexion',
                  style: TextStyle(
                    color: AkwabaColors.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () =>
                    ref.read(authControllerProvider.notifier).logout(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({
    required this.name,
    required this.avatarUrl,
  });

  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final initial =
        name.trim().isNotEmpty ? name.trim().substring(0, 1).toUpperCase() : 'A';
    if (avatarUrl == null || avatarUrl!.isEmpty) {
      return CircleAvatar(
        radius: 32,
        backgroundColor: AkwabaColors.terracottaSoft,
        child: Text(
          initial,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AkwabaColors.terracottaDeep,
          ),
        ),
      );
    }

    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: avatarUrl!,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => CircleAvatar(
          radius: 32,
          backgroundColor: AkwabaColors.terracottaSoft,
          child: Text(
            initial,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AkwabaColors.terracottaDeep,
            ),
          ),
        ),
      ),
    );
  }
}

class _TrustBreakdownWrap extends StatelessWidget {
  const _TrustBreakdownWrap({required this.breakdown});

  final TrustBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final chips = <String>[
      'Base +${breakdown.base}',
      'WhatsApp +${breakdown.phoneVerified}',
      'Selfie 225 +${breakdown.verified225}',
      'Voix +${breakdown.voiceBio}',
      'Profil +${breakdown.completeProfile}',
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: chips
          .map(
            (label) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AkwabaColors.warm,
                borderRadius: BorderRadius.circular(AkwabaRadii.pill),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AkwabaColors.inkSoft,
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}
