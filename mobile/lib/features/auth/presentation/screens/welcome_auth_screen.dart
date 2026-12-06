import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/akwaba_logo.dart';
import '../../../../core/widgets/legal_modal.dart';
import '../../application/auth_controller.dart';
import '../widgets/login_form.dart';
import '../widgets/register_form.dart';
import '../widgets/sandbox_status_pill.dart';

enum _AuthTab { login, register }

class WelcomeAuthScreen extends ConsumerStatefulWidget {
  const WelcomeAuthScreen({super.key});

  @override
  ConsumerState<WelcomeAuthScreen> createState() => _WelcomeAuthScreenState();
}

class _WelcomeAuthScreenState extends ConsumerState<WelcomeAuthScreen> {
  _AuthTab _activeTab = _AuthTab.login;
  bool _retryingHealth = false;

  Future<void> _demoLogin(String persona, String label) async {
    try {
      await ref.read(authControllerProvider.notifier).demoLogin(persona);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Akwaba $label !')),
      );
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AkwabaColors.danger,
        ),
      );
    }
  }

  Future<void> _retryHealth() async {
    setState(() => _retryingHealth = true);
    await ref.read(authControllerProvider.notifier).refreshCapabilities();
    if (mounted) {
      setState(() => _retryingHealth = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const AkwabaLogo(),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SandboxStatusPill(
                      health: authState.health,
                      isChecking: _retryingHealth,
                      onRetry: _retryHealth,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Des rencontres sincères, pensées pour Abidjan et la diaspora.',
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Fini les faux profils et les swipes sans lendemain. Découvrez des célibataires vérifiés par défi selfie 225, écoutez leur vraie voix avant même de voir leur visage et connectez-vous de Cocody à Paris ou Montréal.",
                    style: textTheme.bodyMedium?.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 16),
                  const _EditorialHighlights(),
                  if (authState.sessionExpiredNotice) ...<Widget>[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AkwabaColors.scamBg,
                        borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                        border: Border.all(color: AkwabaColors.scamBorder),
                      ),
                      child: const Text(
                        'Votre session a expiré. Veuillez vous reconnecter.',
                        style: TextStyle(
                          color: AkwabaColors.scamInk,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                  if (authState.publicConfig.demoEnabled) ...<Widget>[
                    const SizedBox(height: 16),
                    Container(
                      key: const Key('demo_entry_box'),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AkwabaColors.surfaceTinted,
                        borderRadius: BorderRadius.circular(AkwabaRadii.md),
                        border: Border.all(color: AkwabaColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const Text(
                            "Accès instantané pour explorer l'application :",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AkwabaColors.ink,
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            key: const Key('demo_kouame_button'),
                            onPressed: authState.isBusy
                                ? null
                                : () => _demoLogin('kouame', 'Kouamé'),
                            icon: const Icon(Icons.person_outline_rounded),
                            label: const Text(
                              'Explorer en tant que Kouamé (Cocody)',
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: const Key('demo_aya_button'),
                            onPressed: authState.isBusy
                                ? null
                                : () => _demoLogin('aya', 'Aya'),
                            icon: const Icon(Icons.person_outline_rounded),
                            label: const Text(
                              "Explorer en tant qu'Aya (Cocody)",
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          SegmentedButton<_AuthTab>(
                            segments: const <ButtonSegment<_AuthTab>>[
                              ButtonSegment<_AuthTab>(
                                value: _AuthTab.login,
                                label: Text('Connexion'),
                              ),
                              ButtonSegment<_AuthTab>(
                                value: _AuthTab.register,
                                label: Text('Créer un compte (18+)'),
                              ),
                            ],
                            selected: <_AuthTab>{_activeTab},
                            onSelectionChanged: (selection) {
                              setState(() => _activeTab = selection.first);
                            },
                          ),
                          const SizedBox(height: 18),
                          if (_activeTab == _AuthTab.login)
                            LoginForm(
                              demoEnabled: authState.publicConfig.demoEnabled,
                            )
                          else
                            const RegisterForm(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton(
                      onPressed: () => showLegalModal(context),
                      child: const Text(
                        'CGU & Politique de confidentialité (ARTCI / RGPD)',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditorialHighlights extends StatelessWidget {
  const _EditorialHighlights();

  @override
  Widget build(BuildContext context) {
    const items = <({IconData icon, String title, String subtitle})>[
      (
        icon: Icons.verified_user_outlined,
        title: 'Bouclier Babi Anti-Brouteurs',
        subtitle:
            'Défi selfie gestuel, score de confiance décomposé et sentinelle anti-arnaque.',
      ),
      (
        icon: Icons.graphic_eq_rounded,
        title: 'Coup de Foudre Vocal',
        subtitle:
            "Écoutez la vraie voix sur chaque profil pour révéler le portrait et lancer l'échange.",
      ),
      (
        icon: Icons.flight_takeoff_rounded,
        title: 'Passeport Babi & Safe Dates',
        subtitle:
            "Matchez avant d'atterrir à Port-Bouët et sortez dans des lieux publics vérifiés.",
      ),
      (
        icon: Icons.payments_outlined,
        title: 'Paiements Mobile Money (GeniusPay)',
        subtitle:
            'Wave, Orange Money, MTN MoMo, Moov et Carte bancaire en FCFA.',
      ),
    ];

    return Column(
      children: items
          .map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AkwabaColors.surface,
                  borderRadius: BorderRadius.circular(AkwabaRadii.md),
                  border: Border.all(color: AkwabaColors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AkwabaColors.terracottaSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        item.icon,
                        size: 18,
                        color: AkwabaColors.terracotta,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AkwabaColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AkwabaColors.inkSoft,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}
