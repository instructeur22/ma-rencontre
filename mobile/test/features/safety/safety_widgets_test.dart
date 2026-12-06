import 'dart:async';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/safety/application/safety_controller.dart';
import 'package:akwaba_mobile/features/safety/data/safety_models.dart';
import 'package:akwaba_mobile/features/safety/data/safety_repository.dart';
import 'package:akwaba_mobile/features/safety/presentation/screens/safety_verification_screen.dart';
import 'package:akwaba_mobile/features/safety/presentation/widgets/safety_sheet_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';

import '../auth/test_fixtures.dart';
import 'safety_controller_test.dart';

class _MockSafetyRepo extends Mock implements SafetyRepository {}

class _MockPicker extends Mock implements ImagePickerPort {}

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockSocket extends Mock implements RealtimeSocket {}

class _MockApiClient extends Mock implements AkwabaApiClient {}

void main() {
  setUpAll(() {
    registerFallbackValue(ImageSource.camera);
    registerFallbackValue(CameraDevice.front);
  });

  group('Safety Widgets & SafetySheetHelper', () {
    late _MockSafetyRepo safetyRepo;
    late _MockPicker picker;
    late _MockAuthRepo authRepo;
    late _MockSocket socket;
    late _MockApiClient apiClient;
    late StreamController<String> unauthorizedController;
    late StreamController<WsEvent> wsController;

    setUp(() {
      safetyRepo = _MockSafetyRepo();
      picker = _MockPicker();
      authRepo = _MockAuthRepo();
      socket = _MockSocket();
      apiClient = _MockApiClient();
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
    });

    tearDown(() async {
      await unauthorizedController.close();
      await wsController.close();
    });

    testWidgets('SafetyVerificationScreen displays challenge, 5-factor breakdown, camera pick, preview & submit', (tester) async {
      final user = buildKouameUser(trustScore: 70).copyWith(verified225: false);
      when(() => authRepo.readStoredToken()).thenAnswer((_) async => 'jwt');
      when(() => authRepo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(user: user, meta: const AppMeta.fallback()),
      );
      when(() => safetyRepo.fetchChallenge()).thenAnswer(
        (_) async => const SafetyChallengeResponse(
          challenge: SelfieChallenge(
            code: 'OPEN_PALM',
            label: 'Montre ta main ouverte à hauteur de l’épaule',
            tip: 'Photo prise sur le vif',
          ),
          verified225: false,
          trustScore: 70,
          aiVisionEnabled: false,
          whatsappSimulator: true,
          breakdown: TrustBreakdown(
            base: 40,
            phoneVerified: 15,
            verified225: 0,
            voiceBio: 10,
            completeProfile: 5,
          ),
        ),
      );
      when(
        () => picker.pickImageBytes(
          source: ImageSource.camera,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 85,
          preferredCameraDevice: CameraDevice.front,
        ),
      ).thenAnswer((_) async => validJpegBytes(length: 128));

      when(
        () => safetyRepo.submitSelfie(
          challengeCode: 'OPEN_PALM',
          imageBase64: any(named: 'imageBase64'),
        ),
      ).thenAnswer(
        (_) async => SelfieVerifyResponse(
          verificationId: 'ver_55',
          status: 'pending_review',
          verified225: false,
          trustScore: 70,
          aiProvider: 'manual_queue',
          aiConfidence: 0.0,
          aiReason: 'Cliché reçu — vérification en cours par notre équipe.',
          challenge: const SelfieChallenge(
            code: 'OPEN_PALM',
            label: 'Montre ta main ouverte',
            tip: 'Photo prise sur le vif',
          ),
          user: user,
        ),
      );

      final container = ProviderContainer(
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
      addTearDown(container.dispose);
      await container.read(authControllerProvider.notifier).bootstrap();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const SafetyVerificationScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bouclier Babi • Selfie 225'), findsOneWidget);
      expect(find.text('70/100'), findsOneWidget);
      expect(find.text('File de modération Bouclier Babi active'), findsOneWidget);
      expect(find.textContaining('Montre ta main ouverte'), findsOneWidget);
      expect(find.text('Base +40 ✓'), findsOneWidget);
      expect(find.text('WhatsApp +15 ✓'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('safety_camera_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('safety_camera_button')));
      await tester.pumpAndSettle();

      expect(find.text('Cliché prêt à envoyer'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('safety_submit_selfie_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('safety_submit_selfie_button')));
      await tester.pumpAndSettle();

      verify(
        () => safetyRepo.submitSelfie(
          challengeCode: 'OPEN_PALM',
          imageBase64: any(named: 'imageBase64'),
        ),
      ).called(1);
    });

    testWidgets('SafetySheetHelper submits report & block actions', (tester) async {
      when(
        () => safetyRepo.reportUser(
          targetId: 'usr_target',
          reason: any(named: 'reason'),
          alsoBlock: true,
        ),
      ).thenAnswer(
        (_) async => const ReportResult(
          reported: true,
          blocked: true,
          targetTrustScore: 40,
        ),
      );
      when(
        () => safetyRepo.blockUser(
          targetId: 'usr_target',
          reason: any(named: 'reason'),
        ),
      ).thenAnswer((_) async {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            safetyRepositoryProvider.overrideWithValue(safetyRepo),
            realtimeSocketProvider.overrideWithValue(socket),
            authRepositoryProvider.overrideWithValue(authRepo),
            apiClientProvider.overrideWithValue(apiClient),
          ],
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () => SafetySheetHelper.showReportBlockSheet(
                      context,
                      targetId: 'usr_target',
                      targetName: 'Koffi',
                    ),
                    child: const Text('Ouvrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('Sécurité Bouclier Babi • Koffi'), findsOneWidget);
      await tester.tap(find.text('Demande d’argent / Arnaque'));
      await tester.pump();

      await tester.ensureVisible(
        find.byKey(const Key('safety_sheet_report_button')),
      );
      await tester.tap(find.byKey(const Key('safety_sheet_report_button')));
      await tester.pumpAndSettle();

      verify(
        () => safetyRepo.reportUser(
          targetId: 'usr_target',
          reason: 'Demande d’argent / Arnaque',
          alsoBlock: true,
        ),
      ).called(1);
      expect(find.text('Koffi signalé(e) et bloqué(e).'), findsOneWidget);

      // Re-open and test block only
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('safety_sheet_block_only_button')),
      );
      await tester.tap(find.byKey(const Key('safety_sheet_block_only_button')));
      await tester.pumpAndSettle();

      verify(
        () => safetyRepo.blockUser(
          targetId: 'usr_target',
          reason: "Bloqué par l'utilisateur",
        ),
      ).called(1);
    });
  });
}
