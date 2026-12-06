import 'package:flutter/material.dart';

import '../theme/akwaba_theme.dart';

Future<void> showLegalModal(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AkwabaRadii.lg),
      ),
      backgroundColor: AkwabaColors.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: const LegalModalContent(),
      ),
    ),
  );
}

class LegalModal {
  static Future<void> show(BuildContext context) => showLegalModal(context);
}

class LegalModalContent extends StatelessWidget {
  const LegalModalContent({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Transparence & Conformité • ARTCI (CI) & RGPD',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AkwabaColors.terracotta,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'CGU & Politique de confidentialité',
                      style: textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Fermer',
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _LegalPoint(
            title: '1. Réservé aux adultes (18+) :',
            body:
                "L'accès à AKWABA est strictement réservé aux personnes majeures. Tout compte signalé ou soupçonné de fraude est banni sans préavis.",
          ),
          const SizedBox(height: 12),
          const _LegalPoint(
            title: '2. Données Bouclier Babi :',
            body:
                'Votre numéro WhatsApp vérifié sert uniquement à la sécurité et à la récupération de compte. Les selfies de défi sont conservés dans un espace privé non public et ne sont jamais affichés aux autres membres.',
          ),
          const SizedBox(height: 12),
          const _LegalPoint(
            title: '3. Paiements GeniusPay :',
            body:
                'Les transactions FCFA sont traitées via GeniusPay ; AKWABA ne stocke jamais vos codes secrets Mobile Money ni vos numéros de carte.',
          ),
          const SizedBox(height: 12),
          const _LegalPoint(
            title: '4. Vos droits (Loi ivoirienne n°2013-450 & RGPD) :',
            body:
                'Vous pouvez modifier vos informations à tout moment et supprimer définitivement votre compte ainsi que tous vos médias depuis Mon Profil → Sécurité & Vie privée.',
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Compris'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalPoint extends StatelessWidget {
  const _LegalPoint({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              height: 1.45,
              color: AkwabaColors.inkSoft,
            ),
        children: <InlineSpan>[
          TextSpan(
            text: '$title ',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AkwabaColors.ink,
            ),
          ),
          TextSpan(text: body),
        ],
      ),
    );
  }
}
