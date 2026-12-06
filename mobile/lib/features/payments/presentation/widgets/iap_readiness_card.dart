import 'package:flutter/material.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../data/payment_models.dart';

class IapReadinessCard extends StatelessWidget {
  const IapReadinessCard({
    super.key,
    required this.capabilities,
    required this.products,
    required this.arbitrationNote,
    required this.isLoading,
    required this.isPurchasing,
    this.statusMessage,
    required this.onRestorePurchases,
    required this.onPurchaseSku,
  });

  final StoreBillingCapabilities? capabilities;
  final List<StoreProductInfo> products;
  final StoreArbitrationNote arbitrationNote;
  final bool isLoading;
  final bool isPurchasing;
  final String? statusMessage;
  final VoidCallback onRestorePurchases;
  final ValueChanged<String> onPurchaseSku;

  @override
  Widget build(BuildContext context) {
    final caps = capabilities;
    final storeAvailable = caps?.storeAvailable == true;
    final configuredSkus = caps?.configuredSkus ?? const <StoreSkuDefinition>[];

    return Card(
      key: const Key('iap_readiness_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: storeAvailable
                        ? AkwabaColors.lagoonSoft
                        : AkwabaColors.warm,
                    borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  ),
                  child: Icon(
                    Icons.storefront_outlined,
                    size: 20,
                    color: storeAvailable
                        ? AkwabaColors.lagoon
                        : AkwabaColors.inkSoft,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Architecture Paiements : Web GeniusPay vs Mobile Flutter',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Apple App Store / Google Play — prêt pour synchronisation reçus',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AkwabaColors.lagoon,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (caps != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AkwabaColors.surfaceTinted,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(color: AkwabaColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${caps.platformLabel} • ${storeAvailable ? 'Disponible' : 'Mode abstraction locale'}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AkwabaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      caps.statusMessage,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            if (statusMessage != null && statusMessage!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AkwabaColors.goldSoft,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(color: AkwabaColors.border),
                ),
                child: Text(
                  statusMessage!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AkwabaColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (configuredSkus.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'Produits Store configurés (${configuredSkus.length} SKU)',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.inkSoft,
                    ),
              ),
              const SizedBox(height: 8),
              ...configuredSkus.map((skuDef) {
                StoreProductInfo? matched;
                for (final p in products) {
                  if (p.sku == skuDef.sku) {
                    matched = p;
                    break;
                  }
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${skuDef.title} (${skuDef.sku})',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AkwabaColors.ink,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (matched != null)
                        TextButton(
                          onPressed:
                              isPurchasing ? null : () => onPurchaseSku(skuDef.sku),
                          child: Text(matched.formattedPrice),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AkwabaColors.warm,
                            borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                          ),
                          child: Text(
                            skuDef.isSubscription ? 'Pass' : 'Pack',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AkwabaColors.inkSoft,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ],
            if (arbitrationNote.web.isNotEmpty ||
                arbitrationNote.flutterStoresDigital.isNotEmpty ||
                arbitrationNote.flutterStoresPhysical.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              if (arbitrationNote.flutterStoresDigital.isNotEmpty)
                _ArbitrationRow(
                  label: 'Biens numériques Stores',
                  value: arbitrationNote.flutterStoresDigital,
                ),
              if (arbitrationNote.flutterStoresPhysical.isNotEmpty)
                _ArbitrationRow(
                  label: 'Safe Dates / Physique',
                  value: arbitrationNote.flutterStoresPhysical,
                ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('iap_restore_button'),
                onPressed: isLoading ? null : onRestorePurchases,
                icon: const Icon(Icons.restore_rounded, size: 18),
                label: const Text('Restaurer mes achats'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArbitrationRow extends StatelessWidget {
  const _ArbitrationRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        '• $label : $value',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}
