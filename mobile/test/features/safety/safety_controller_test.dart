import 'dart:async';
import 'dart:typed_data';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/safety/application/safety_controller.dart';
import 'package:akwaba_mobile/features/safety/data/safety_models.dart';
import 'package:akwaba_mobile/features/safety/data/safety_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';

import '../auth/test_fixtures.dart';

class MockSafetyRepository extends Mock implements SafetyRepository {}

class MockImagePickerPort extends Mock implements ImagePickerPort {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockRealtimeSocket extends Mock implements RealtimeSocket {}

class MockAkwabaApiClient extends Mock implements AkwabaApiClient {}

Uint8List validJpegBytes({int length = 64}) {
  final list = Uint8List(length);
  list[0] = 0xFF;
  list[1] = 0xD8;
  list[2] = 0xFF;
  list[3] = 0xE0;
  return list;
}

Uint8List validPngBytes({int length = 64}) {
  final list = Uint8List(length);
  list[0] = 0x89;
  list[1] = 0x50;
  list[2] = 0x4E;
  list[3] = 0x47;
  return list;
}

Uint8List validWebpBytes({int length = 64}) {
  final list = Uint8List(length);
  list[0] = 0x52; // R
  list[1] = 0x49; // I
  list[2] = 0x46; // F
  list[3] = 0x46; // F
  list[8] = 0x57; // W
  list[9] = 0x45; // E
  list[10] = 0x42; // B
  list[11] = 0x50; // P
  return list;
}

void main() {
  setUpAll(() {
    registerFallbackValue(ImageSource.camera);
    registerFallbackValue(CameraDevice.front);
  });

  group('SafetyController', () {
    late MockSafetyRepository safetyRepo;
    late MockImagePickerPort picker;
    late MockAuthRepository authRepo;
    late MockRealtimeSocket socket;
    late MockAkwabaApiClient apiClient;
    late StreamController<String> unauthorizedController;
    late StreamController<WsEvent> wsController;
    late ProviderContainer container;

    setUp(() async {
      safetyRepo = MockSafetyRepository();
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

      final initialUser = buildKouameUser(trustScore: 70);
      when(() => authRepo.readStoredToken()).thenAnswer((_) async => 'jwt_k');
      when(() => authRepo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(
          user: initialUser,
          meta: const AppMeta.fallback(),
        ),
      );

      container = ProviderContainer(
        overrides: [
          safetyRepositoryProvider.overrideWithValue(safetyRepo),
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

    test('validates JPEG, PNG, WebP magic bytes and rejects invalid/oversized selfies', () async {
      final controller = container.read(safetyControllerProvider.notifier);

      // Too small (< 32 bytes)
      expect(controller.setSelfieBytes(validJpegBytes(length: 16)), isFalse);
      expect(
        container.read(safetyControllerProvider).errorMessage,
        contains('trop petit'),
      );

      // Invalid header
      expect(controller.setSelfieBytes(Uint8List(64)), isFalse);
      expect(
        container.read(safetyControllerProvider).errorMessage,
        contains('JPEG, PNG ou WebP'),
      );

      // Too large (> 3 MB)
      expect(
        controller.setSelfieBytes(
          validJpegBytes(length: SafetyController.maxSelfieBytes + 1),
        ),
        isFalse,
      );
      expect(
        container.read(safetyControllerProvider).errorMessage,
        contains('3 Mo'),
      );

      // Valid JPEG, PNG, WebP
      expect(controller.setSelfieBytes(validJpegBytes()), isTrue);
      expect(
        container.read(safetyControllerProvider).pendingImageDataUri,
        startsWith('data:image/jpeg;base64,'),
      );

      expect(controller.setSelfieBytes(validPngBytes()), isTrue);
      expect(
        container.read(safetyControllerProvider).pendingImageDataUri,
        startsWith('data:image/png;base64,'),
      );

      expect(controller.setSelfieBytes(validWebpBytes()), isTrue);
      expect(
        container.read(safetyControllerProvider).pendingImageDataUri,
        startsWith('data:image/webp;base64,'),
      );
    });

    test('pickSelfie uses front camera and submitSelfie updates AuthController user', () async {
      const challengeResp = SafetyChallengeResponse(
        challenge: SelfieChallenge(
          code: 'THUMBS_UP_225',
          label: 'Pouce levé',
          tip: 'Sourire naturel',
        ),
        verified225: false,
        trustScore: 70,
        aiVisionEnabled: false,
        whatsappSimulator: true,
        breakdown: TrustBreakdown(base: 40, phoneVerified: 15, voiceBio: 10),
      );
      when(() => safetyRepo.fetchChallenge())
          .thenAnswer((_) async => challengeResp);
      when(
        () => picker.pickImageBytes(
          source: ImageSource.camera,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 85,
          preferredCameraDevice: CameraDevice.front,
        ),
      ).thenAnswer((_) async => validJpegBytes());

      final updatedUser = buildKouameUser(trustScore: 95);
      when(
        () => safetyRepo.submitSelfie(
          challengeCode: 'THUMBS_UP_225',
          imageBase64: any(named: 'imageBase64'),
        ),
      ).thenAnswer(
        (_) async => SelfieVerifyResponse(
          verificationId: 'ver_1',
          status: 'verified',
          verified225: true,
          trustScore: 95,
          aiProvider: 'gemini',
          aiConfidence: 0.95,
          aiReason: 'Validé',
          challenge: challengeResp.challenge,
          user: updatedUser,
        ),
      );

      final controller = container.read(safetyControllerProvider.notifier);
      await controller.loadChallenge();

      final picked = await controller.pickSelfie(source: ImageSource.camera);
      expect(picked, isTrue);

      final res = await controller.submitSelfie();
      expect(res?.verified225, isTrue);
      expect(container.read(safetyControllerProvider).pendingImageBytes, isNull);
      expect(container.read(authControllerProvider).user?.trustScore, 95);
      expect(container.read(authControllerProvider).user?.verified225, isTrue);
    });

    test('WsVerificationUpdated updates SafetyState and syncs AuthController', () async {
      const initialChallenge = SafetyChallengeResponse(
        challenge: SelfieChallenge(
          code: 'VICTORY_CHIN',
          label: 'Signe V',
          tip: 'Lumière',
        ),
        verified225: false,
        trustScore: 70,
        aiVisionEnabled: false,
        whatsappSimulator: true,
        breakdown: TrustBreakdown(base: 40, phoneVerified: 15),
      );
      when(() => safetyRepo.fetchChallenge())
          .thenAnswer((_) async => initialChallenge);
      when(() => authRepo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(
          user: buildKouameUser(trustScore: 95),
          meta: const AppMeta.fallback(),
        ),
      );

      final controller = container.read(safetyControllerProvider.notifier);
      await controller.loadChallenge();

      wsController.add(
        const WsVerificationUpdated(
          verificationId: 'ver_ws',
          status: 'verified',
          verified225: true,
          trustScore: 95,
          note: 'Validé par modération',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final safetyState = container.read(safetyControllerProvider);
      expect(safetyState.challengeResponse?.verified225, isTrue);
      expect(safetyState.challengeResponse?.trustScore, 95);
      expect(safetyState.wsNotification, contains('Vérifié 225 activé'));
      expect(container.read(authControllerProvider).user?.verified225, isTrue);
      expect(container.read(authControllerProvider).user?.trustScore, 95);
    });

    test('loadChallenge non-fatal failure in silent mode leaves errorMessage null', () async {
      when(() => safetyRepo.fetchChallenge()).thenThrow(
        const ApiException(code: 'NETWORK_ERROR', message: 'Offline'),
      );

      final controller = container.read(safetyControllerProvider.notifier);
      await controller.loadChallenge(silent: true);

      final state = container.read(safetyControllerProvider);
      expect(state.isLoadingChallenge, isFalse);
      expect(state.errorMessage, isNull);
    });

    test('reportUser and blockUser reset isReportingOrBlocking on non-ApiException', () async {
      when(
        () => safetyRepo.reportUser(
          targetId: 'usr_target',
          reason: any(named: 'reason'),
          alsoBlock: true,
        ),
      ).thenThrow(const FormatException('unexpected report payload'));
      when(
        () => safetyRepo.blockUser(
          targetId: 'usr_target',
          reason: any(named: 'reason'),
        ),
      ).thenThrow(StateError('unexpected block failure'));

      final controller = container.read(safetyControllerProvider.notifier);

      await expectLater(
        () => controller.reportUser(targetId: 'usr_target'),
        throwsA(isA<ApiException>()),
      );
      var state = container.read(safetyControllerProvider);
      expect(state.isReportingOrBlocking, isFalse);
      expect(state.errorMessage, isNotNull);

      await expectLater(
        () => controller.blockUser(targetId: 'usr_target'),
        throwsA(isA<ApiException>()),
      );
      state = container.read(safetyControllerProvider);
      expect(state.isReportingOrBlocking, isFalse);
      expect(state.errorMessage, isNotNull);
    });
  });
}
