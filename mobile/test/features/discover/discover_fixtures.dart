import 'package:akwaba_mobile/features/discover/data/discover_models.dart';
import 'package:akwaba_mobile/features/likes/data/likes_models.dart';

Map<String, dynamic> ayaProfileJson({
  String id = 'usr_aya',
  String name = 'Aya',
  int age = 26,
  String voiceNoteUrl = '/assets/audio/aya-voice.wav',
  int score = 94,
  bool verified225 = true,
  bool onlineStatus = true,
  bool passportActive = false,
  String passportTargetCity = '',
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'age': age,
    'gender': 'woman',
    'commune': 'Cocody • Riviera',
    'city': 'Abidjan',
    'countryCode': 'CI',
    'isDiaspora': false,
    'passportActive': passportActive,
    'passportTargetCity': passportTargetCity,
    'passportArrivalDate': '',
    'passportDepartureDate': '',
    'intention': 'Relation sérieuse',
    'profession': 'Directrice Artistique',
    'bio': 'Passionnée par les arts visuels et les brunchs à Cocody.',
    'secretPrompt': 'Un vrai sourire et un bon attiéké poisson braisé.',
    'avatarUrl': '/assets/profiles/aya.jpg',
    'voiceNoteUrl': voiceNoteUrl,
    'voiceDurationSec': voiceNoteUrl.isEmpty ? 0 : 4,
    'tags': <String>['Art', 'Brunch', 'Zouglou', 'Grand-Bassam', 'Café'],
    'vraiBabi': <String, dynamic>{
      'dish': 'Attiéké poisson braisé',
      'music': 'Zouglou & ambiance',
      'outing': 'Café / Brunch à Cocody',
      'family_vision': 'Complices modernes & ambitieux',
      'rhythm': 'Équilibré & posé',
    },
    'tonightAvailable': true,
    'tonightMood': '☕ Café posé à Cocody Deux-Plateaux',
    'verified225': verified225,
    'trustScore': 98,
    'trustBreakdown': <String, dynamic>{
      'base': 40,
      'phoneVerified': 15,
      'verified225': 25,
      'voiceBio': 10,
      'completeProfile': 8,
    },
    'onlineStatus': onlineStatus,
    'hasBoost': false,
    'compatibility': <String, dynamic>{
      'score': score,
      'reasons': <String>[
        'Même intention : Relation sérieuse',
        'Accord culturel Vrai Babi sur 3 réponses',
        'Même zone : Cocody • Riviera',
      ],
      'commonTags': <String>['Art', 'Café'],
      'sharedQuizTraits': <Map<String, dynamic>>[
        <String, dynamic>{
          'key': 'dish',
          'label': 'Ton incontournable du dimanche à Abidjan ?',
          'value': 'Attiéké poisson braisé',
        },
      ],
      'breakdown': <String, dynamic>{
        'baseline': 18,
        'intention': 30,
        'culture': 26,
        'interests': 12,
        'geography': 8,
      },
    },
  };
}

PublicProfile buildAyaProfile({
  String id = 'usr_aya',
  String name = 'Aya',
  int age = 26,
  String voiceNoteUrl = '/assets/audio/aya-voice.wav',
  int score = 94,
  bool verified225 = true,
  bool onlineStatus = true,
  bool passportActive = false,
  String passportTargetCity = '',
}) {
  return PublicProfile.fromJson(
    ayaProfileJson(
      id: id,
      name: name,
      age: age,
      voiceNoteUrl: voiceNoteUrl,
      score: score,
      verified225: verified225,
      onlineStatus: onlineStatus,
      passportActive: passportActive,
      passportTargetCity: passportTargetCity,
    ),
  );
}

Map<String, dynamic> nadiaBlurredJson({String id = 'usr_nadia'}) {
  return <String, dynamic>{
    'id': id,
    'name': 'N•••',
    'age': 28,
    'commune': 'Cocody • Riviera',
    'intention': 'Mariage & Valeurs',
    'verified225': true,
    'compatibility': <String, dynamic>{
      'score': 89,
      'reasons': <String>['Valeurs familiales proches'],
      'commonTags': <String>[],
      'sharedQuizTraits': <Map<String, dynamic>>[],
      'breakdown': <String, dynamic>{
        'baseline': 18,
        'intention': 25,
        'culture': 24,
        'interests': 10,
        'geography': 8,
      },
    },
    'avatarUrl': '/assets/profiles/nadia.jpg',
    'blurred': true,
  };
}

PublicProfile buildNadiaBlurredProfile({String id = 'usr_nadia'}) {
  return PublicProfile.fromJson(nadiaBlurredJson(id: id));
}

Map<String, dynamic> swipeMatchSnakeCaseJson({
  String matchId = 'match_kouame_aya',
  int score = 94,
  int isSuperMatch = 1,
}) {
  return <String, dynamic>{
    'id': matchId,
    'user_a': 'usr_kouame',
    'user_b': 'usr_aya',
    'compatibility_score': score,
    'is_super_match': isSuperMatch,
    'created': true,
    'partner': ayaProfileJson(),
  };
}

Map<String, dynamic> getMatchesCamelCaseJson({
  String matchId = 'match_kouame_aya',
  int score = 94,
  bool isSuperMatch = true,
}) {
  return <String, dynamic>{
    'id': matchId,
    'compatibilityScore': score,
    'isSuperMatch': isSuperMatch,
    'createdAt': '2026-12-01T10:00:00Z',
    'unreadCount': 2,
    'lastMessage': <String, dynamic>{
      'id': 'msg_1',
      'content': 'Akwaba ! On prend un café à Cocody ?',
      'msg_type': 'text',
      'sender_id': 'usr_aya',
      'created_at': '2026-12-01T10:05:00Z',
      'scam_flagged': 0,
    },
    'partner': ayaProfileJson(),
  };
}

MatchModel buildSampleMatch({
  String matchId = 'match_kouame_aya',
  int score = 94,
}) {
  return MatchModel.fromJson(
    getMatchesCamelCaseJson(matchId: matchId, score: score),
  );
}

AdmirerItem buildLockedAdmirer({String id = 'usr_nadia'}) {
  return AdmirerItem(
    swipeId: 3,
    action: 'super_like',
    unlocked: false,
    createdAt: '2026-12-01T09:00:00Z',
    profile: buildNadiaBlurredProfile(id: id),
  );
}

AdmirerItem buildUnlockedAdmirer({
  String id = 'usr_nadia',
  String name = 'Nadia',
}) {
  return AdmirerItem(
    swipeId: 3,
    action: 'like',
    unlocked: true,
    createdAt: '2026-12-01T09:00:00Z',
    profile: buildAyaProfile(id: id, name: name, age: 28),
  );
}
