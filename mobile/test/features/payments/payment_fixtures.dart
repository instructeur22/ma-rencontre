import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/payments/payments.dart';

import '../auth/test_fixtures.dart';

Map<String, dynamic> storeCatalogJson() => <String, dynamic>{
      'subscriptions': <Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'djo_3d',
          'name': 'Pass Djô • 3 Jours',
          'priceXof': 1000,
          'durationDays': 3,
          'caurisBonus': 120,
          'tagline': 'Idéal pour un week-end à Abidjan',
          'perks': <String>[
            'Likes & rewinds illimités pendant 72h',
            '120 Cauris offerts',
            'Badge priorité découverte',
          ],
        },
        <String, dynamic>{
          'code': 'babi_gold',
          'name': 'Pass Babi Gold • 1 Mois',
          'priceXof': 3500,
          'durationDays': 30,
          'caurisBonus': 500,
          'popular': true,
          'tagline': 'L’expérience complète AKWABA',
          'perks': <String>[
            'Passeport Babi activé',
            '500 Cauris offerts',
            'Visibilité renforcée à Cocody & Zone 4',
          ],
        },
        <String, dynamic>{
          'code': 'diaspora_vip',
          'name': 'Pass Diaspora VIP • 1 Mois',
          'priceXof': 9500,
          'durationDays': 30,
          'caurisBonus': 1500,
          'tagline': 'Pont direct Diaspora ↔ Côte d’Ivoire',
          'perks': <String>[
            'DM Directs inclus',
            '1 500 Cauris offerts',
            'Mode Incognito illimité',
          ],
        },
      ],
      'caurisPacks': <Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'cauris_250',
          'name': 'Petit Panier • 250 Cauris',
          'priceXof': 500,
          'caurisAmount': 250,
          'tagline': 'Pour quelques Super Likes',
        },
        <String, dynamic>{
          'code': 'cauris_850',
          'name': 'Coffre Babi • 850 Cauris',
          'priceXof': 1500,
          'caurisAmount': 850,
          'popular': true,
          'tagline': 'Le meilleur rapport Cauris/FCFA',
        },
        <String, dynamic>{
          'code': 'cauris_3200',
          'name': 'Trésor Royal • 3 200 Cauris',
          'priceXof': 5000,
          'caurisAmount': 3200,
          'tagline': 'Pour cadeaux et boosts à volonté',
        },
      ],
      'caurisActions': <Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'direct_dm',
          'label': 'DM Direct avant match',
          'costCauris': 100,
        },
        <String, dynamic>{
          'code': 'reveal_admirer',
          'label': 'Révéler un admirateur',
          'costCauris': 120,
        },
        <String, dynamic>{
          'code': 'boost_24h',
          'label': 'Boost Tête d’affiche 24h',
          'costCauris': 150,
        },
        <String, dynamic>{
          'code': 'rewind_pass',
          'label': 'Revenir sur un profil passé',
          'costCauris': 60,
        },
        <String, dynamic>{
          'code': 'incognito_7d',
          'label': 'Mode Incognito 7 jours',
          'costCauris': 200,
        },
      ],
      'culturalGifts': <Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'rose_abidjan',
          'name': 'Rose d’Abidjan',
          'emoji': '🌹',
          'costCauris': 50,
          'message': 'Une attention délicate.',
        },
        <String, dynamic>{
          'code': 'bissap_frais',
          'name': 'Bissap Royal Glacé',
          'emoji': '🍷',
          'costCauris': 80,
          'message': 'À ta santé !',
        },
        <String, dynamic>{
          'code': 'cacao_grand_cru',
          'name': 'Cacao Grand Cru 225',
          'emoji': '🍫',
          'costCauris': 150,
          'message': 'Douceur ivoirienne.',
        },
        <String, dynamic>{
          'code': 'escapade_assinie',
          'name': 'Couronne Sunset Assinie',
          'emoji': '👑',
          'costCauris': 400,
          'message': 'Royal !',
        },
      ],
      'paymentMethods': <Map<String, dynamic>>[
        <String, dynamic>{
          'code': 'wave',
          'label': 'Wave Côte d’Ivoire',
          'badge': 'Le plus rapide • Frais bas',
          'operatorFeePct': 0.015,
          'geniusFeePct': 0.01,
          'geniusFixedXof': 100,
          'countries': <String>['CI', 'SN'],
        },
        <String, dynamic>{
          'code': 'orange_money',
          'label': 'Orange Money',
          'badge': 'Mobile Money #1 UEMOA',
          'operatorFeePct': 0.035,
          'geniusFeePct': 0.01,
          'geniusFixedXof': 100,
          'countries': <String>['CI', 'SN', 'ML', 'BF'],
        },
        <String, dynamic>{
          'code': 'mtn_money',
          'label': 'MTN MoMo',
          'badge': 'Instantané CI',
          'operatorFeePct': 0.035,
          'geniusFeePct': 0.01,
          'geniusFixedXof': 100,
          'countries': <String>['CI', 'BJ', 'CM'],
        },
        <String, dynamic>{
          'code': 'moov_money',
          'label': 'Moov Money',
          'badge': 'Mobile Money CI & Togo',
          'operatorFeePct': 0.035,
          'geniusFeePct': 0.01,
          'geniusFixedXof': 100,
          'countries': <String>['CI', 'TG', 'BJ'],
        },
        <String, dynamic>{
          'code': 'card',
          'label': 'Carte Visa / Mastercard',
          'badge': 'Diaspora & International',
          'operatorFeePct': 0.05,
          'geniusFeePct': 0.01,
          'geniusFixedXof': 100,
          'countries': <String>['ALL'],
        },
      ],
      'storeArbitrationNote': <String, dynamic>{
        'web': 'GeniusPay gère l’ensemble des paiements Web.',
        'flutterStoresDigital':
            'Les biens numériques (Cauris & Pass) passent par Apple IAP / Google Play Billing.',
        'flutterStoresPhysical':
            'Les réservations Safe Dates physiques restent encaissées via GeniusPay.',
      },
    };

Map<String, dynamic> walletSummaryJson({
  int caurisBalance = 350,
  int checkinStreak = 1,
  String? lastCheckinDate,
  String subscriptionTier = 'free',
  String? subscriptionExpiresAt,
  bool passportActive = false,
  String passportTargetCity = '',
}) {
  final userMap = kouameJson(
    caurisBalance: caurisBalance,
    passportActive: passportActive,
    passportTargetCity: passportTargetCity,
  )
    ..['checkinStreak'] = checkinStreak
    ..['lastCheckinDate'] = lastCheckinDate
    ..['subscriptionTier'] = subscriptionTier
    ..['subscriptionExpiresAt'] = subscriptionExpiresAt;

  return <String, dynamic>{
    'user': userMap,
    'transactions': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'tx_seed_welcome',
        'user_id': 'usr_kouame',
        'tx_type': 'credit',
        'amount_cauris': 350,
        'reason': 'Bonus de bienvenue AKWABA',
        'reference': 'WELCOME-225',
        'created_at': '2026-11-28 12:00:00',
      },
      <String, dynamic>{
        'id': 'tx_boost_1',
        'user_id': 'usr_kouame',
        'tx_type': 'debit',
        'amount_cauris': 150,
        'reason': 'Boost Tête d’affiche 24h',
        'reference': 'BOOST-001',
        'created_at': '2026-11-28T14:30:00.000Z',
      },
    ],
    'orders': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'ORD-1A2B3C4D',
        'reference': 'MTX-998877',
        'user_id': 'usr_kouame',
        'provider': 'geniuspay',
        'payment_method': 'wave',
        'item_code': 'babi_gold',
        'item_type': 'subscription',
        'amount_xof': 3500,
        'fees_xof': 188,
        'net_amount_xof': 3312,
        'currency': 'XOF',
        'status': 'completed',
        'checkout_url': 'https://pay.geniuspay.ci/sandbox/MTX-998877',
        'customer_phone': '+2250708112233',
        'metadata_json':
            '{"order_id":"ORD-1A2B3C4D","product_name":"Pass Babi Gold • 1 Mois","item_code":"babi_gold"}',
        'environment': 'sandbox',
        'fulfilled': 1,
        'created_at': '2026-11-28 11:15:00',
        'completed_at': '2026-11-28 11:16:00',
      },
      <String, dynamic>{
        'id': 'ORD-5E6F7G8H',
        'reference': 'MTX-PENDING1',
        'user_id': 'usr_kouame',
        'provider': 'geniuspay',
        'payment_method': null,
        'item_code': 'cauris_250',
        'item_type': 'cauris_pack',
        'amount_xof': 500,
        'fees_xof': 113,
        'net_amount_xof': 387,
        'currency': 'XOF',
        'status': 'pending',
        'checkout_url': 'https://pay.geniuspay.ci/sandbox/MTX-PENDING1',
        'customer_phone': '+2250708112233',
        'metadata_json': 'not-valid-json',
        'environment': 'sandbox',
        'fulfilled': 0,
        'created_at': '2026-11-28 12:10:00',
        'completed_at': null,
      },
    ],
  };
}

Map<String, dynamic> checkoutResponseJson({
  String reference = 'MTX-CHECKOUT-01',
  bool simulated = false,
  String? checkoutUrl = 'https://pay.geniuspay.ci/sandbox/MTX-CHECKOUT-01',
}) =>
    <String, dynamic>{
      'orderId': 'ORD-NEW-001',
      'reference': reference,
      'amountXof': 3500,
      'feesXof': 188,
      'netAmountXof': 3312,
      'currency': 'XOF',
      'status': 'pending',
      'checkoutUrl': checkoutUrl,
      'environment': 'sandbox',
      'simulated': simulated,
      'item': <String, dynamic>{
        'code': 'babi_gold',
        'name': 'Pass Babi Gold • 1 Mois',
        'itemType': 'subscription',
      },
    };

Map<String, dynamic> safeDateBookingResponseJson({
  String reference = 'MTX-DATE-01',
  bool simulated = false,
}) =>
    <String, dynamic>{
      'bookingId': 'book_cocody_01',
      'reference': reference,
      'totalXof': 10000,
      'checkoutUrl': 'https://pay.geniuspay.ci/sandbox/$reference',
      'environment': 'sandbox',
      'simulated': simulated,
      'spot': <String, dynamic>{
        'id': 'spot_1',
        'name': 'Rooftop Laguna Zone 4',
        'commune': 'Marcory',
      },
    };

Map<String, dynamic> paymentStatusJson({
  String reference = 'MTX-CHECKOUT-01',
  String status = 'completed',
  int fulfilled = 1,
  String grantedSummary = 'Pass Babi Gold • 1 Mois activé + 500 Cauris',
  UserSelf? user,
}) =>
    <String, dynamic>{
      'order': <String, dynamic>{
        'id': 'ORD-NEW-001',
        'reference': reference,
        'user_id': 'usr_kouame',
        'provider': 'geniuspay',
        'payment_method': 'wave',
        'item_code': 'babi_gold',
        'item_type': 'subscription',
        'amount_xof': 3500,
        'fees_xof': 188,
        'net_amount_xof': 3312,
        'currency': 'XOF',
        'status': status,
        'checkout_url': 'https://pay.geniuspay.ci/sandbox/$reference',
        'customer_phone': '+2250708112233',
        'metadata_json': '{"product_name":"Pass Babi Gold • 1 Mois"}',
        'environment': 'sandbox',
        'fulfilled': fulfilled,
        'created_at': '2026-11-28 12:10:00',
        'completed_at': fulfilled == 1 ? '2026-11-28 12:11:00' : null,
      },
      'grantedSummary': grantedSummary,
      'user': user != null
          ? (kouameJson(caurisBalance: user.caurisBalance)
            ..['subscriptionTier'] = user.subscriptionTier)
          : (kouameJson(caurisBalance: 850)..['subscriptionTier'] = 'babi_gold'),
    };

StoreCatalog buildSampleCatalog() => StoreCatalog.fromJson(storeCatalogJson());

WalletSummary buildSampleWallet({
  int caurisBalance = 350,
  int checkinStreak = 1,
  String? lastCheckinDate,
  String subscriptionTier = 'free',
  String? subscriptionExpiresAt,
  bool passportActive = false,
  String passportTargetCity = '',
}) =>
    WalletSummary.fromJson(
      walletSummaryJson(
        caurisBalance: caurisBalance,
        checkinStreak: checkinStreak,
        lastCheckinDate: lastCheckinDate,
        subscriptionTier: subscriptionTier,
        subscriptionExpiresAt: subscriptionExpiresAt,
        passportActive: passportActive,
        passportTargetCity: passportTargetCity,
      ),
    );

const PublicConfig sandboxUiEnabledConfig = PublicConfig(
  environment: 'development',
  demoEnabled: true,
  sandboxSimulators: true,
  paymentSandboxUi: true,
  whatsappConfigured: false,
  emailResetConfigured: false,
);
