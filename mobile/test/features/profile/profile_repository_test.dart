import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/features/profile/data/profile_models.dart';
import 'package:akwaba_mobile/features/profile/data/profile_repository.dart';
import 'package:akwaba_mobile/features/voice/data/voice_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../auth/test_fixtures.dart';

class MockAkwabaApiClient extends Mock implements AkwabaApiClient {}

void main() {
  group('ApiProfileRepository & ProfileModels', () {
    late MockAkwabaApiClient apiClient;
    late ApiProfileRepository repo;

    setUp(() {
      apiClient = MockAkwabaApiClient();
      repo = ApiProfileRepository(apiClient);
    });

    test('ProfileUpdateRequest omits external https avatarUrl (Rule D5) and limits tags to 12', () {
      final tags = List<String>.generate(15, (i) => 'Tag$i');
      final reqExternal = ProfileUpdateRequest(
        name: 'Kouamé',
        age: 29,
        lookingFor: 'women',
        commune: 'Cocody • Riviera',
        city: 'Abidjan',
        intention: 'Relation sérieuse',
        profession: 'Architecte',
        bio: 'Bio test suffisamment longue pour AKWABA.',
        secretPrompt: 'Secret',
        avatarUrl: 'https://evil.example.com/pic.jpg',
        tags: tags,
        vraiBabi: const <String, String>{'dish': 'Attiéké poisson braisé'},
        tonightAvailable: true,
        tonightMood: 'Café posé à Cocody Deux-Plateaux',
      );

      final jsonExternal = reqExternal.toJson();
      expect(jsonExternal.containsKey('avatarUrl'), isFalse);
      expect((jsonExternal['tags'] as List<String>).length, 12);

      final reqLocal = ProfileUpdateRequest(
        name: 'Kouamé',
        age: 29,
        lookingFor: 'women',
        commune: 'Cocody • Riviera',
        city: 'Abidjan',
        intention: 'Relation sérieuse',
        profession: 'Architecte',
        bio: 'Bio',
        secretPrompt: 'Secret',
        avatarUrl: '/assets/profiles/kouame.jpg',
        tags: const <String>['Café'],
        vraiBabi: const <String, String>{},
        tonightAvailable: false,
        tonightMood: '',
      );
      expect(reqLocal.toJson()['avatarUrl'], '/assets/profiles/kouame.jpg');
    });

    test('PassportUpdateRequest explicitly sends empty targetCity on deactivation', () {
      const deactivate = PassportUpdateRequest(
        active: false,
        targetCity: 'Abidjan',
        arrivalDate: '2026-12-01',
        departureDate: '2026-12-15',
      );
      expect(deactivate.toJson(), <String, dynamic>{
        'active': false,
        'targetCity': '',
        'arrivalDate': '',
        'departureDate': '',
      });
    });

    test('updateProfile, uploadAvatar, uploadVoice, passport, incognito, boost, changePassword, deleteAccount', () async {
      final updatedJson = kouameJson(
        passportActive: true,
        passportTargetCity: 'Paris',
        incognito: true,
      );
      when(() => apiClient.put('/profiles/me', data: any(named: 'data')))
          .thenAnswer((_) async => <String, dynamic>{'user': updatedJson});
      when(() => apiClient.post('/profiles/me/avatar', data: any(named: 'data')))
          .thenAnswer(
        (_) async => <String, dynamic>{
          'avatarUrl': '/uploads/avatars/k.jpg',
          'user': updatedJson,
        },
      );
      when(() => apiClient.post('/profiles/me/voice', data: any(named: 'data')))
          .thenAnswer(
        (_) async => <String, dynamic>{
          'voiceNoteUrl': '/uploads/voices/k.m4a',
          'voiceDurationSec': 12,
          'trustScore': 95,
          'user': updatedJson,
        },
      );
      when(() => apiClient.post('/profiles/me/passport', data: any(named: 'data')))
          .thenAnswer((_) async => <String, dynamic>{'user': updatedJson});
      when(() => apiClient.post('/profiles/me/incognito', data: any(named: 'data')))
          .thenAnswer(
        (_) async => <String, dynamic>{'incognito': true, 'user': updatedJson},
      );
      when(() => apiClient.post('/profiles/me/boost', data: any(named: 'data')))
          .thenAnswer(
        (_) async => <String, dynamic>{
          'boostExpiresAt': '2026-11-29T12:00:00Z',
          'user': updatedJson,
        },
      );
      when(
        () => apiClient.post('/auth/change-password', data: any(named: 'data')),
      ).thenAnswer(
        (_) async => <String, dynamic>{
          'updated': true,
          'message': 'Mot de passe modifié.',
        },
      );
      when(() => apiClient.delete('/auth/me', data: any(named: 'data')))
          .thenAnswer(
        (_) async => <String, dynamic>{'deleted': true, 'removedFiles': 2},
      );

      final user1 = await repo.updateProfile(
        const ProfileUpdateRequest(
          name: 'Kouamé',
          age: 29,
          lookingFor: 'women',
          commune: 'Cocody • Riviera',
          city: 'Abidjan',
          intention: 'Relation sérieuse',
          profession: 'Architecte',
          bio: 'Bio',
          secretPrompt: 'Secret',
          tags: <String>['Café'],
          vraiBabi: <String, String>{},
          tonightAvailable: false,
          tonightMood: '',
        ),
      );
      expect(user1.id, 'usr_kouame');

      final avatarRes = await repo.uploadAvatar('data:image/jpeg;base64,AAA');
      expect(avatarRes.avatarUrl, '/uploads/avatars/k.jpg');

      final voiceRes = await repo.uploadVoice(
        const RecordedClip(
          base64Data: 'AAAA',
          mimeType: 'audio/mp4',
          durationSec: 12,
        ),
      );
      expect(voiceRes.voiceDurationSec, 12);

      final passportUser = await repo.updatePassport(
        const PassportUpdateRequest(active: true, targetCity: 'Paris'),
      );
      expect(passportUser.passportActive, isTrue);

      final incogUser = await repo.toggleIncognito();
      expect(incogUser.incognito, isTrue);

      final boostUser = await repo.activateBoost();
      expect(boostUser.id, 'usr_kouame');

      final pwdMsg = await repo.changePassword(
        currentPassword: 'old',
        newPassword: 'newPassword123',
      );
      expect(pwdMsg, 'Mot de passe modifié.');

      await repo.deleteAccount(password: 'newPassword123');
      verify(
        () => apiClient.delete(
          '/auth/me',
          data: <String, dynamic>{'password': 'newPassword123'},
        ),
      ).called(1);
    });
  });
}
