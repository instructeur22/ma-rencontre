import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../../../core/widgets/trust_badge.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../auth/data/auth_models.dart';
import '../../../safety/application/safety_controller.dart';
import '../../../safety/presentation/widgets/safety_selfie_card.dart';
import '../../application/profile_controller.dart';
import '../widgets/account_security_card.dart';
import '../widgets/passport_babi_card.dart';
import '../widgets/profile_edit_form.dart';
import '../widgets/voice_bio_studio_card.dart';

class ProfileTabScreen extends ConsumerStatefulWidget {
  const ProfileTabScreen({super.key});

  @override
  ConsumerState<ProfileTabScreen> createState() => _ProfileTabScreenState();
}

class _ProfileTabScreenState extends ConsumerState<ProfileTabScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(safetyControllerProvider.notifier).loadChallenge(silent: true);
      }
    });
  }

  Future<void> _handleBoost(UserSelf user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Activer Boost 24h'),
        content: const Text(
          'Votre profil sera mis en avant pendant 24h dans Découvrir. Coût : 150 Cauris.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const Key('profile_confirm_boost_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Activer (150 Cauris)'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    try {
      await ref.read(profileControllerProvider.notifier).activateBoost();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Boost Tête d’affiche activé pour 24h !'),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted && !e.isInsufficientCauris) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _handleIncognito(UserSelf user) async {
    final activating = !user.incognito;
    final hasFreeTier = user.subscriptionTier == 'babi_gold' ||
        user.subscriptionTier == 'diaspora_vip';

    if (activating && !hasFreeTier) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Activer le Mode Incognito'),
          content: const Text(
            'Le Mode Incognito masque votre profil sauf aux personnes que vous aimez. Chaque activation coûte 200 Cauris (gratuit avec Pass Babi Gold ou Diaspora VIP).',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              key: const Key('profile_confirm_incognito_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Activer (200 Cauris)'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) {
        return;
      }
    }

    try {
      final updated =
          await ref.read(profileControllerProvider.notifier).toggleIncognito();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              updated.incognito
                  ? 'Mode Incognito activé.'
                  : 'Profil visible dans la découverte.',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted && !e.isInsufficientCauris) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      safetyControllerProvider.select((s) => s.wsNotification),
      (previous, next) {
        if (next != null && next != previous && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(next)),
          );
        }
      },
    );

    final authState = ref.watch(authControllerProvider);
    final profileState = ref.watch(profileControllerProvider);
    final appConfig = ref.watch(appConfigProvider);
    final user = authState.user;

    if (user == null) {
      if (authState.status == AuthStatus.unauthenticated) {
        return const SizedBox.shrink();
      }
      return const Center(child: CircularProgressIndicator());
    }

    final avatarUrl = appConfig.resolveMediaUrl(user.avatarUrl);
    final textTheme = Theme.of(context).textTheme;
    final boostDate = FrenchFormatters.parseServerTimestamp(user.boostExpiresAt);
    final hasActiveBoost =
        boostDate != null && boostDate.isAfter(DateTime.now().toUtc());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
        // 1. Profile Header Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _ProfileAvatar(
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
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${user.commune} • ${user.city}',
                            style: textTheme.bodyMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: TrustBadge(
                        verified225: user.verified225,
                        trustScore: user.trustScore,
                        onlineStatus: user.tonightAvailable,
                      ),
                    ),
                    if (user.subscriptionTier != 'free')
                      _HeaderPill(
                        label: _tierLabel(user.subscriptionTier),
                        bg: AkwabaColors.goldSoft,
                        fg: AkwabaColors.ink,
                      ),
                    if (hasActiveBoost)
                      const _HeaderPill(
                        label: 'Boost 24h actif',
                        bg: AkwabaColors.terracottaSoft,
                        fg: AkwabaColors.terracottaDeep,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.icon(
                      key: const Key('profile_boost_button'),
                      onPressed: profileState.isActivatingBoost
                          ? null
                          : () => _handleBoost(user),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: Text(
                        profileState.isActivatingBoost
                            ? 'Activation...'
                            : 'Activer Boost 24h (150 Cauris)',
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('profile_incognito_button'),
                      onPressed: profileState.isTogglingIncognito
                          ? null
                          : () => _handleIncognito(user),
                      icon: Icon(
                        user.incognito
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_outlined,
                        size: 18,
                      ),
                      label: Text(
                        user.incognito
                            ? 'Mode Incognito : Activé'
                            : 'Basculer Mode Incognito',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. Trust Meter Card (Rule D8: direct server values + M1 WhatsApp button key)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Score de Confiance Bouclier Babi',
                        style: textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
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
                const SizedBox(height: 10),
                Text(
                  'Complétez la vérification Selfie 225 et ajoutez votre note vocale pour maximiser vos matchs.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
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
                            overflow: TextOverflow.ellipsis,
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

        // 3. Referral Code Card
        if (user.referralCode.isNotEmpty) ...<Widget>[
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.card_giftcard_rounded,
                color: AkwabaColors.gold,
              ),
              title: const Text(
                'Mon code parrain (+100 Cauris par ami inscrit)',
              ),
              subtitle: Text(user.referralCode),
              trailing: IconButton(
                key: const Key('profile_copy_referral_button'),
                tooltip: 'Copier',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: user.referralCode),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Code parrain copié : ${user.referralCode}'),
                      ),
                    );
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 4. Bouclier Babi Selfie 225 Card
        const SafetySelfieCard(embedded: true),
        const SizedBox(height: 14),

        // 5. La Voix d'Abidjan Bio Studio
        const VoiceBioStudioCard(),
        const SizedBox(height: 14),

        // 6. Passeport Babi Card
        const PassportBabiCard(),
        const SizedBox(height: 14),

        // 7. Mon Profil, Ce Soir & Quiz Vrai Babi Form
        const ProfileEditForm(),
        const SizedBox(height: 14),

        // 8. Sécurité & Vie privée Card
        const AccountSecurityCard(),
        ],
      ),
    );
  }

  static String _tierLabel(String tier) {
    switch (tier) {
      case 'djo_3d':
        return 'Pass Djo 3j';
      case 'babi_gold':
        return 'Babi Gold';
      case 'diaspora_vip':
        return 'Diaspora VIP';
      default:
        return tier;
    }
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AkwabaRadii.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({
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
