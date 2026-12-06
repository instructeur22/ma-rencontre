import 'package:akwaba_mobile/features/auth/data/auth_models.dart';

Map<String, dynamic> kouameJson({
  bool phoneVerified = true,
  int trustScore = 95,
  int caurisBalance = 350,
  bool passportActive = false,
  String passportTargetCity = '',
  bool incognito = false,
}) {
  return <String, dynamic>{
    'id': 'usr_kouame',
    'email': 'kouame@akwaba.ci',
    'phone': '+2250708112233',
    'phoneVerified': phoneVerified,
    'name': 'Kouamé',
    'age': 29,
    'gender': 'man',
    'lookingFor': 'women',
    'commune': 'Cocody • Riviera',
    'city': 'Abidjan',
    'countryCode': 'CI',
    'isDiaspora': false,
    'passportActive': passportActive,
    'passportTargetCity': passportTargetCity,
    'passportArrivalDate': '',
    'passportDepartureDate': '',
    'intention': 'Relation sérieuse',
    'profession': 'Architecte Digital & Fintech',
    'bio': 'Basé à la Riviera Golf...',
    'secretPrompt': 'Un coucher de soleil...',
    'avatarUrl': '/assets/profiles/kouame.jpg',
    'voiceNoteUrl': '/assets/audio/koffi-voice.wav',
    'voiceDurationSec': 4,
    'tags': <String>['Architecture', 'Fintech', 'Grand-Bassam', 'Zouglou', 'Café'],
    'vraiBabi': <String, dynamic>{
      'dish': 'Attiéké poisson braisé',
      'music': 'Zouglou & ambiance',
      'outing': 'Café / Brunch à Cocody',
      'family_vision': 'Complices modernes & ambitieux',
      'rhythm': 'Entrepreneur(e) toujours en mouvement',
    },
    'tonightAvailable': true,
    'tonightMood': '☕ Café posé à Cocody Deux-Plateaux',
    'incognito': incognito,
    'verified225': true,
    'trustScore': trustScore,
    'trustBreakdown': <String, dynamic>{
      'base': 40,
      'phoneVerified': phoneVerified ? 15 : 0,
      'verified225': 25,
      'voiceBio': 10,
      'completeProfile': 10,
    },
    'caurisBalance': caurisBalance,
    'subscriptionTier': 'free',
    'subscriptionExpiresAt': null,
    'boostExpiresAt': null,
    'referralCode': 'AKW-KOUAME225',
    'checkinStreak': 0,
    'lastCheckinDate': null,
  };
}

UserSelf buildKouameUser({
  bool phoneVerified = true,
  int trustScore = 95,
  int caurisBalance = 350,
  bool passportActive = false,
  String passportTargetCity = '',
  bool incognito = false,
}) {
  return UserSelf.fromJson(
    kouameJson(
      phoneVerified: phoneVerified,
      trustScore: trustScore,
      caurisBalance: caurisBalance,
      passportActive: passportActive,
      passportTargetCity: passportTargetCity,
      incognito: incognito,
    ),
  );
}

const PublicConfig demoEnabledConfig = PublicConfig(
  environment: 'production',
  demoEnabled: true,
  sandboxSimulators: true,
  paymentSandboxUi: false,
  whatsappConfigured: false,
  emailResetConfigured: false,
);

const HealthStatus onlineHealthStatus = HealthStatus(
  success: true,
  service: 'akwaba-api',
  version: '1.0.0',
  environment: 'production',
  databaseEngine: 'postgresql',
  geniusPayMode: 'sandbox',
  whatsappOtpMode: 'local-simulator',
  selfieVisionAi: 'manual-moderation',
  timestamp: '2026-11-28T12:03:02.598Z',
);
