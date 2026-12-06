import 'dart:convert';

import 'package:akwaba_mobile/features/chat/chat.dart';

Map<String, dynamic> rawSqlMessageJson({
  String id = 'msg_1',
  String matchId = 'match_kouame_aya',
  String senderId = 'usr_aya',
  String recipientId = 'usr_kouame',
  String msgType = 'text',
  String content = 'Akwaba Kouamé !',
  String mediaUrl = '',
  Object? metadataJson = '{}',
  Object scamFlagged = 0,
  String scamReason = '',
  Object isRead = 1,
  String createdAt = '2026-12-01 10:00:00',
}) {
  return <String, dynamic>{
    'id': id,
    'match_id': matchId,
    'sender_id': senderId,
    'recipient_id': recipientId,
    'msg_type': msgType,
    'content': content,
    'media_url': mediaUrl,
    'metadata_json': metadataJson,
    'scam_flagged': scamFlagged,
    'scam_reason': scamReason,
    'is_read': isRead,
    'created_at': createdAt,
  };
}

Map<String, dynamic> rawVoiceMessageJson({
  String id = 'msg_voice_1',
  String matchId = 'match_kouame_aya',
  String senderId = 'usr_aya',
  String recipientId = 'usr_kouame',
  int durationSec = 4,
}) {
  return rawSqlMessageJson(
    id: id,
    matchId: matchId,
    senderId: senderId,
    recipientId: recipientId,
    msgType: 'voice',
    content: 'Note vocale d’Aya (0:04)',
    mediaUrl: '/assets/audio/aya-voice.wav',
    metadataJson: jsonEncode(<String, dynamic>{'durationSec': durationSec}),
  );
}

Map<String, dynamic> rawGiftMessageJson({
  String id = 'msg_gift_1',
  String matchId = 'match_kouame_aya',
  String senderId = 'usr_kouame',
  String recipientId = 'usr_aya',
  String code = 'rose_abidjan',
  String name = 'Rose d’Abidjan',
  String emoji = '🌹',
  int costCauris = 50,
  String message = 'Une attention élégante pour ouvrir la discussion',
}) {
  return rawSqlMessageJson(
    id: id,
    matchId: matchId,
    senderId: senderId,
    recipientId: recipientId,
    msgType: 'gift',
    content: '$emoji $name',
    metadataJson: jsonEncode(<String, dynamic>{
      'code': code,
      'name': name,
      'emoji': emoji,
      'costCauris': costCauris,
      'message': message,
    }),
  );
}

Map<String, dynamic> rawDateInviteMessageJson({
  String id = 'msg_invite_1',
  String matchId = 'match_kouame_aya',
  String senderId = 'usr_aya',
  String recipientId = 'usr_kouame',
  String status = 'pending',
  String proposedDate = 'Vendredi • 19h00',
  String note = 'On admire la lagune ?',
}) {
  return rawSqlMessageJson(
    id: id,
    matchId: matchId,
    senderId: senderId,
    recipientId: recipientId,
    msgType: 'date_invite',
    content: 'Invitation Safe Date : La Lagune Sky Lounge',
    metadataJson: jsonEncode(<String, dynamic>{
      'spot': <String, dynamic>{
        'id': 'spot_zone4_rooftop',
        'name': 'La Lagune Sky Lounge',
        'commune': 'Marcory • Zone 4',
        'image_url': '/assets/venues/zone4-rooftop.jpg',
        'perk_akwaba': 'Table réservée côté vue + accueil prioritaire Safe Date',
        'budget_xof': '10 000 – 22 000 FCFA / pers.',
      },
      'proposedDate': proposedDate,
      'note': note,
      'status': status,
      'proposedBy': senderId,
    }),
  );
}

Map<String, dynamic> partnerJson({
  String id = 'usr_aya',
  String name = 'Aya',
  int age = 26,
  String commune = 'Cocody • Riviera',
  bool verified225 = true,
  int trustScore = 98,
  bool onlineStatus = true,
  int compatibilityScore = 94,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'age': age,
    'gender': 'woman',
    'commune': commune,
    'city': 'Abidjan',
    'avatarUrl': '/assets/profiles/aya.jpg',
    'voiceNoteUrl': '/assets/audio/aya-voice.wav',
    'voiceDurationSec': 4,
    'verified225': verified225,
    'trustScore': trustScore,
    'onlineStatus': onlineStatus,
    'tonightMood': '🥂 Verre en terrasse à Cocody Ambassades',
    'compatibility': <String, dynamic>{'score': compatibilityScore},
  };
}

Map<String, dynamic> matchThreadJson({
  String id = 'match_kouame_aya',
  int compatibilityScore = 94,
  bool isSuperMatch = true,
  int unreadCount = 1,
  Map<String, dynamic>? lastMessage,
  Map<String, dynamic>? partner,
  bool useSnakeCaseMatchFields = false,
}) {
  return <String, dynamic>{
    'id': id,
    if (useSnakeCaseMatchFields)
      'compatibility_score': compatibilityScore
    else
      'compatibilityScore': compatibilityScore,
    if (useSnakeCaseMatchFields)
      'is_super_match': isSuperMatch ? 1 : 0
    else
      'isSuperMatch': isSuperMatch,
    'createdAt': '2026-12-01T10:00:00.000Z',
    'unreadCount': unreadCount,
    'lastMessage': lastMessage ?? rawVoiceMessageJson(),
    'partner': partner ?? partnerJson(),
  };
}

MatchThread buildSampleMatchThread({
  String id = 'match_kouame_aya',
  int unreadCount = 1,
}) {
  return MatchThread.fromJson(
    matchThreadJson(id: id, unreadCount: unreadCount),
  );
}
