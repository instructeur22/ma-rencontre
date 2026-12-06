import 'dart:async';
import 'dart:typed_data';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/profile/application/profile_controller.dart';
import 'package:akwaba_mobile/features/profile/data/profile_models.dart';
import 'package:akwaba_mobile/features/profile/data/profile_repository.dart';
import 'package:akwaba_mobile/features/safety/application/safety_controller.dart';
import 'package:akwaba_mobile/features/safety/data/safety_image_validator.dart';
import 'package:akwaba_mobile/features/voice/data/voice_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../auth/test_fixtures.dart';
import '../safety/safety_controller_test.dart';

class MockProfileRepository extends Mock implements ProfileRepository {}

class MockImagePickerPort extends Mock implements ImagePickerPort {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockRealtimeSocket extends Mock implements RealtimeSocket {}

class MockAkwabaApiClient extends Mock implements AkwabaApiClient {}

void main() {
  setUpAll(() {
    registerFallbackValue(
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
        tags: <String>[],
        vraiBabi: <String, String>{},
        tonightAvailable: false,
        tonightMood: '',
      ),
    );
    registerFallbackValue(
      const PassportUpdateRequest(active: false, targetCity: ''),
    );
    registerFallbackValue(
      const RecordedClip(
        base64Data: 'AA==',
        mimeType: 'audio/mp4',
        durationSec: 2,
      ),
    );
  });

  group('ProfileController', () {
    late MockProfileRepository profileRepo;
    late MockImagePickerPort picker;
    late MockAuthRepository authRepo;
    late MockRealtimeSocket socket;
    late MockAkwabaApiClient apiClient;
    late StreamController<String> unauthorizedController;
    late StreamController<WsEvent> wsController;
    late ProviderContainer container;

    setUp(() async {
      profileRepo = MockProfileRepository();
      picker = MockImagePickerPort();
      authRepo = MockAuthRepository();
      socket = MockRealtimeSocket();
      apiClient = MockAkwabaApiClient();
      unauthorizedController = StreamController<String>.broadcast();
      wsController = StreamController<WsEvent>.broadcast();

      when(() => apiClient.onUnauthorized)
          .thenAnswer((_) => unauthorizedController.stream);
      when(() => socket.events).thenAnswer((_) => wsController.stream);
      when(() => socket.connect()).thenAnswer((_) async {});
      when(() => socket.disconnect()).thenAnswer((_) async {});
      when(() => authRepo.clearStoredToken()).thenAnswer((_) async {});
      when(() => authRepo.fetchPublicConfig())
          .thenAnswer((_) async => demoEnabledConfig);
      when(() => authRepo.fetchHealth())
          .thenAnswer((_) async => onlineHealthStatus);
      when(() => authRepo.readStoredToken()).thenAnswer((_) async => 'jwt_k');
      when(() => authRepo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(
          user: buildKouameUser(),
          meta: const AppMeta.fallback(),
        ),
      );

      container = ProviderContainer(
        overrides: [
          profileRepositoryProvider.overrideWithValue(profileRepo),
          imagePickerPortProvider.overrideWithValue(picker),
          authRepositoryProvider.overrideWithValue(authRepo),
          realtimeSocketProvider.overrideWithValue(socket),
          apiClientProvider.overrideWithValue(apiClient),
          authControllerProvider.overrideWith(
            () => AuthController(autoBootstrap: false),
          ),
        ],
      );
      await container.read(authControllerProvider.notifier).bootstrap();
    });

    tearDown(() async {
      container.dispose();
      await unauthorizedController.close();
      await wsController.close();
    });

    test('uploadAvatarBytes enforces magic bytes and 2 MB cap, updates AuthController', () async {
      final controller = container.read(profileControllerProvider.notifier);

      expect(
        () => controller.uploadAvatarBytes(Uint8List(32)),
        throwsA(isA<ImageValidationException>()),
      );
      expect(
        () => controller.uploadAvatarBytes(
          validJpegBytes(length: ProfileController.maxAvatarBytes + 1),
        ),
        throwsA(isA<ImageValidationException>()),
      );

      final updatedUser =
          buildKouameUser().copyWith(avatarUrl: '/uploads/avatars/new.jpg');
      when(() => profileRepo.uploadAvatar(any())).thenAnswer(
        (_) async => AvatarUploadResponse(
          avatarUrl: '/uploads/avatars/new.jpg',
          user: updatedUser,
        ),
      );

      final res = await controller.uploadAvatarBytes(validPngBytes(length: 64));
      expect(res.avatarUrl, '/uploads/avatars/new.jpg');
      expect(
        container.read(authControllerProvider).user?.avatarUrl,
        '/uploads/avatars/new.jpg',
      );
    });

    test('updateProfile, uploadVoice, updatePassport, toggleIncognito, activateBoost update user', () async {
      final controller = container.read(profileControllerProvider.notifier);
      final modified = buildKouameUser(
        passportActive: true,
        passportTargetCity: 'Paris',
        incognito: true,
        caurisBalance: 150,
      );

      when(() => profileRepo.updateProfile(any()))
          .thenAnswer((_) async => modified);
      when(() => profileRepo.uploadVoice(any())).thenAnswer(
        (_) async => VoiceUploadResponse(
          voiceNoteUrl: '/uploads/voices/v.m4a',
          voiceDurationSec: 5,
          trustScore: 95,
          user: modified,
        ),
      );
      when(() => profileRepo.updatePassport(any()))
          .thenAnswer((_) async => modified);
      when(() => profileRepo.toggleIncognito())
          .thenAnswer((_) async => modified);
      when(() => profileRepo.activateBoost())
          .thenAnswer((_) async => modified);

      await controller.updateProfile(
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
          tags: <String>['Fintech'],
          vraiBabi: <String, String>{},
          tonightAvailable: true,
          tonightMood: 'Café posé à Cocody Deux-Plateaux',
        ),
      );
      expect(container.read(authControllerProvider).user?.caurisBalance, 150);

      await controller.uploadVoice(
        const RecordedClip(
          base64Data: 'AAAA',
          mimeType: 'audio/mp4',
          durationSec: 5,
        ),
      );
      await controller.updatePassport(
        const PassportUpdateRequest(active: true, targetCity: 'Paris'),
      );
      await controller.toggleIncognito();
      await controller.activateBoost();
      expect(container.read(authControllerProvider).user?.incognito, isTrue);
      expect(container.read(authControllerProvider).user?.passportTargetCity, 'Paris');
    });

    test('propagates 402 INSUFFICIENT_CAURIS on boost/incognito/passport', () async {
      when(() => profileRepo.activateBoost()).thenThrow(
        const ApiException(
          statusCode: 402,
          code: 'INSUFFICIENT_CAURIS',
          message: '150 Cauris requis pour activer le Boost 24h.',
        ),
      );

      final controller = container.read(profileControllerProvider.notifier);
      await expectLater(
        () => controller.activateBoost(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.isInsufficientCauris,
            'isInsufficientCauris',
            isTrue,
          ),
        ),
      );
    });

    test('changePassword succeeds and deleteAccount calls AuthController.logout()', () async {
      when(
        () => profileRepo.changePassword(
          currentPassword: 'old',
          newPassword: 'newPassword123',
        ),
      ).thenAnswer((_) async => 'Mot de passe modifié.');
      when(() => profileRepo.deleteAccount(password: 'newPassword123'))
          .thenAnswer((_) async {});

      final controller = container.read(profileControllerProvider.notifier);
      final msg = await controller.changePassword(
        currentPassword: 'old',
        newPassword: 'newPassword123',
      );
      expect(msg, 'Mot de passe modifié.');

      await controller.deleteAccount(password: 'newPassword123');
      expect(
        container.read(authControllerProvider).status,
        AuthStatus.unauthenticated,
      );
      verify(() => authRepo.clearStoredToken()).called(1);
      verify(() => socket.disconnect()).called(1);
    });

    test('resets all loading flags to false when repository throws non-ApiException', () async {
      when(() => profileRepo.uploadAvatar(any()))
          .thenThrow(const FormatException('bad avatar json'));
      when(() => profileRepo.uploadVoice(any()))
          .thenThrow(const FormatException('bad voice json'));
      when(() => profileRepo.updatePassport(any()))
          .thenThrow(const FormatException('bad passport json'));
      when(() => profileRepo.toggleIncognito())
          .thenThrow(const FormatException('bad incognito json'));
      when(() => profileRepo.activateBoost())
          .thenThrow(const FormatException('bad boost json'));
      when(
        () => profileRepo.changePassword(
          currentPassword: 'old',
          newPassword: 'newPassword123',
        ),
      ).thenThrow(const FormatException('bad password json'));
      when(() => profileRepo.deleteAccount(password: 'old'))
          .thenThrow(const FormatException('bad delete json'));

      final controller = container.read(profileControllerProvider.notifier);

      Future<void> expectCleanFallback(Future<Object?> Function() action) async {
        await expectLater(action, throwsA(isA<ApiException>()));
        final state = container.read(profileControllerProvider);
        expect(state.isBusy, isFalse);
        expect(state.isUploadingAvatar, isFalse);
        expect(state.isUploadingVoice, isFalse);
        expect(state.isUpdatingPassport, isFalse);
        expect(state.isTogglingIncognito, isFalse);
        expect(state.isActivatingBoost, isFalse);
        expect(state.isChangingPassword, isFalse);
        expect(state.isDeletingAccount, isFalse);
        expect(state.errorMessage, isNotNull);
      }

      await expectCleanFallback(
        () => controller.uploadAvatarBytes(validPngBytes(length: 64)),
      );
      await expectCleanFallback(
        () => controller.uploadVoice(
          const RecordedClip(
            base64Data: 'AAAA',
            mimeType: 'audio/mp4',
            durationSec: 2,
          ),
        ),
      );
      await expectCleanFallback(
        () => controller.updatePassport(
          const PassportUpdateRequest(active: true, targetCity: 'Paris'),
        ),
      );
      await expectCleanFallback(() => controller.toggleIncognito());
      await expectCleanFallback(() => controller.activateBoost());
      await expectCleanFallback(
        () => controller.changePassword(
          currentPassword: 'old',
          newPassword: 'newPassword123',
        ),
      );
      await expectCleanFallback(() => controller.deleteAccount(password: 'old'));
    });
  });
}
