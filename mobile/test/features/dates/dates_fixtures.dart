import 'package:akwaba_mobile/features/dates/dates.dart';

Map<String, dynamic> rawSpotJson({
  String id = 'spot_zone4_rooftop',
  String name = 'La Lagune Sky Lounge',
  String commune = 'Marcory • Zone 4',
  String category = 'Rooftop Sunset',
  String vibe = 'Vue panoramique sur la lagune Ébrié',
  String budgetXof = '10 000 – 22 000 FCFA / pers.',
  int ticketPriceXof = 8000,
  String imageUrl = '/assets/venues/zone4-rooftop.jpg',
  String perkAkwaba = 'Table réservée côté vue + accueil prioritaire Safe Date',
  String nextEventTitle = 'Afterwork Diaspora & Abidjan Connect',
  String nextEventDate = 'Vendredi • 19h30',
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'commune': commune,
    'category': category,
    'vibe': vibe,
    'budget_xof': budgetXof,
    'ticket_price_xof': ticketPriceXof,
    'image_url': imageUrl,
    'perk_akwaba': perkAkwaba,
    'next_event_title': nextEventTitle,
    'next_event_date': nextEventDate,
  };
}

Map<String, dynamic> rawCocodySpotJson() => rawSpotJson(
      id: 'spot_cocody_bistro',
      name: 'Kawa & Coco • Bistro Jardin',
      commune: 'Cocody • Ambassades',
      category: 'Café Chic & Brunch',
      vibe: 'Intime, lumineux et idéal pour une première conversation vraie',
      budgetXof: '6 000 – 14 000 FCFA / pers.',
      ticketPriceXof: 5000,
      imageUrl: '/assets/venues/cocody-bistro.jpg',
      perkAkwaba:
          '2 jus de bissap ou cafés ivoiriens offerts sur présentation du Pass AKWABA',
      nextEventTitle: 'Brunch Rencontres Célibataires Vérifiés 225',
      nextEventDate: 'Dimanche • 11h30',
    );

Map<String, dynamic> rawBookingJson({
  String id = 'book_1',
  String spotId = 'spot_zone4_rooftop',
  String userId = 'usr_kouame',
  String bookingDate = 'Vendredi • 19h30',
  int guestsCount = 2,
  int totalXof = 16000,
  String paymentReference = 'MTX-BOOK-1',
  String status = 'pending',
  String spotName = 'La Lagune Sky Lounge',
  String spotCommune = 'Marcory • Zone 4',
}) {
  return <String, dynamic>{
    'id': id,
    'spot_id': spotId,
    'user_id': userId,
    'partner_id': '',
    'booking_date': bookingDate,
    'guests_count': guestsCount,
    'total_xof': totalXof,
    'payment_reference': paymentReference,
    'status': status,
    'created_at': '2026-12-01 12:00:00',
    'spot_name': spotName,
    'spot_commune': spotCommune,
  };
}

Map<String, dynamic> tonightProfileJson({
  String id = 'usr_aya',
  String name = 'Aya',
  int age = 26,
  String commune = 'Cocody • Riviera',
  String tonightMood = '🥂 Verre en terrasse à Cocody Ambassades',
  int compatibilityScore = 94,
  bool onlineStatus = true,
  bool verified225 = true,
  int trustScore = 98,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'age': age,
    'commune': commune,
    'city': 'Abidjan',
    'avatarUrl': '/assets/profiles/aya.jpg',
    'verified225': verified225,
    'trustScore': trustScore,
    'onlineStatus': onlineStatus,
    'tonightAvailable': true,
    'tonightMood': tonightMood,
    'compatibility': <String, dynamic>{
      'score': compatibilityScore,
      'reasons': <String>['Même commune Cocody'],
    },
  };
}

Map<String, dynamic> bookingCreateResponseJson({
  String bookingId = 'book_new_1',
  String reference = 'MTX-DATE-1',
  int totalXof = 16000,
  String? checkoutUrl = 'https://pay.genius.ci/checkout/MTX-DATE-1',
  bool simulated = false,
}) {
  return <String, dynamic>{
    'bookingId': bookingId,
    'reference': reference,
    'totalXof': totalXof,
    'checkoutUrl': checkoutUrl,
    'environment': 'sandbox',
    'simulated': simulated,
    'spot': rawSpotJson(),
  };
}

SafeDateSpot buildSampleSpot() => SafeDateSpot.fromJson(rawSpotJson());
