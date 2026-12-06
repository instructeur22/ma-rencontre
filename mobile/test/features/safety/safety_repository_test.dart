import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/features/safety/data/safety_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../auth/test_fixtures.dart';

class MockAkwabaApiClient extends Mock implements AkwabaApiClient {}

void main() {
  group('ApiSafetyRepository', () {
    late MockAkwabaApiClient apiClient;
    late ApiSafetyRepository repo;

    setUp(() {
      apiClient = MockAkwabaApiClient();
      repo = ApiSafetyRepository(apiClient);
    });

    test('fetchChallenge parses challenge, breakdown (selfieVerified225), and latestVerification', () async {
      when(() => apiClient.get('/safety/challenge')).thenAnswer(
        (_) async => <String, dynamic>{
          'challenge': <String, dynamic>{
            'code': 'OPEN_PALM',
            'label': 'Montre ta main ouverte à hauteur de l’épaule',
            'tip': 'Photo prise sur le vif — aucune photo galerie acceptée.',
          },
          'verified225': false,
          'trustScore': 65,
          'aiVisionEnabled': false,
          'whatsappSimulator': true,
          'latestVerification': <String, dynamic>{
            'id': 'ver_123',
            'challengeCode': 'OPEN_PALM',
            'challengeLabel': 'Main ouverte',
            'status': 'pending_review',
            'aiProvider': 'manual_queue',
            'aiConfidence': 0,
            'aiReason': 'Cliché transmis à la modération.',
            'reviewerNote': '',
            'reviewedAt': '',
            'createdAt': '2026-11-28T10:00:00.000Z',
          },
          'breakdown': <String, dynamic>{
            'base': 40,
            'phoneVerified': 15,
            'selfieVerified225': 0,
            'voiceBio': 10,
            'completeProfile': 0,
          },
        },
      );

      final result = await repo.fetchChallenge();

      expect(result.challenge.code, 'OPEN_PALM');
      expect(result.verified225, isFalse);
      expect(result.trustScore, 65);
      expect(result.aiVisionEnabled, isFalse);
      expect(result.latestVerification?.id, 'ver_123');
      expect(result.latestVerification?.isPending, isTrue);
      expect(result.breakdown.phoneVerified, 15);
      expect(result.breakdown.verified225, 0);
      expect(result.breakdown.voiceBio, 10);
    });

    test('submitSelfie posts challengeCode & imageBase64 and parses response with user', () async {
      when(
        () => apiClient.post(
          '/safety/verify-selfie',
          data: <String, dynamic>{
            'challengeCode': 'VICTORY_CHIN',
            'imageBase64': 'data:image/jpeg;base64,AAAA',
          },
        ),
      ).thenAnswer(
        (_) async => <String, dynamic>{
          'verificationId': 'ver_999',
          'status': 'verified',
          'verified225': true,
          'trustScore': 95,
          'aiProvider': 'gemini:2.5-flash',
          'aiConfidence': 0.96,
          'aiReason': 'Geste validé.',
          'challenge': <String, dynamic>{
            'code': 'VICTORY_CHIN',
            'label': 'Signe V',
            'tip': 'Bien éclairé',
          },
          'user': kouameJson(trustScore: 95),
        },
      );

      final res = await repo.submitSelfie(
        challengeCode: 'VICTORY_CHIN',
        imageBase64: 'data:image/jpeg;base64,AAAA',
      );

      expect(res.verificationId, 'ver_999');
      expect(res.status, 'verified');
      expect(res.verified225, isTrue);
      expect(res.trustScore, 95);
      expect(res.user?.id, 'usr_kouame');
    });

    test('reportUser and blockUser send expected payloads', () async {
      when(
        () => apiClient.post(
          '/safety/report',
          data: <String, dynamic>{
            'targetId': 'usr_bad',
            'reason': 'Arnaque',
            'alsoBlock': true,
          },
        ),
      ).thenAnswer(
        (_) async => <String, dynamic>{
          'reported': true,
          'blocked': true,
          'targetTrustScore': 25,
        },
      );

      when(
        () => apiClient.post(
          '/safety/block',
          data: <String, dynamic>{
            'targetId': 'usr_bad2',
            'reason': 'Bloqué',
          },
        ),
      ).thenAnswer((_) async => <String, dynamic>{'blocked': true});

      final reportRes = await repo.reportUser(
        targetId: 'usr_bad',
        reason: 'Arnaque',
        alsoBlock: true,
      );
      expect(reportRes.reported, isTrue);
      expect(reportRes.blocked, isTrue);
      expect(reportRes.targetTrustScore, 25);

      await repo.blockUser(targetId: 'usr_bad2', reason: 'Bloqué');
      verify(
        () => apiClient.post(
          '/safety/block',
          data: <String, dynamic>{
            'targetId': 'usr_bad2',
            'reason': 'Bloqué',
          },
        ),
      ).called(1);
    });
  });
}
