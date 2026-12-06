import 'dart:async';
import 'dart:typed_data';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/profile/application/profile_controller.dart';
import 'package:akwaba_mobile/features/profile/data/profile_models.dart';
import 'package:akwaba_mobile/features/profile/data/profile_repository.dart';
import 'package:akwaba_mobile/features/profile/presentation/screens/profile_tab_screen.dart';
import 'package:akwaba_mobile/features/safety/application/safety_controller.dart';
import 'package:akwaba_mobile/features/safety/data/safety_models.dart';
import 'package:akwaba_mobile/features/safety/data/safety_repository.dart';
import 'package:akwaba_mobile/features/voice/application/voice_player_controller.dart';
import 'package:akwaba_mobile/features/voice/data/voice_models.dart';
import 'package:akwaba_mobile/features/voice/data/voice_recorder_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../auth/test_fixtures.dart';
import '../safety/safety_controller_test.dart';

class _MockProfileRepo extends Mock implements ProfileRepository {}

class _MockSafetyRepo extends Mock implements SafetyRepository {}

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockSocket extends Mock implements RealtimeSocket {}

class _MockApiClient extends Mock implements AkwabaApiClient {}

class _MockVoiceRecorderService extends Mock implements VoiceRecorderService {}

class _MockAudioPlayerAdapter extends Mock implements AudioPlayerAdapter {}

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue(ImageSource.gallery);
    registerFallbackValue(CameraDevice.rear);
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
        base64Data: 'AAAA',
        mimeType: 'audio/wav',
        durationSec: 2,
      ),
    );
  });

  group('ProfileTabScreen', () {
    late _MockProfileRepo profileRepo;
    late _MockSafetyRepo safetyRepo;
    late _MockAuthRepo authRepo;
    late _MockSocket socket;
    late _MockApiClient apiClient;
    late _MockVoiceRecorderService voiceRecorder;
    late _MockAudioPlayerAdapter playerAdapter;
    late MockImagePickerPort imagePicker;
    late StreamController<String> unauthorizedController;
    late StreamController<WsEvent> wsController;
    late StreamController<double> ampController;
    late StreamController<RecordedClip> autoStopController;
    late StreamController<Duration> posController;
    late StreamController<Duration?> durController;
    late StreamController<PlayerState> playerStateController;

    setUp(() {
      profileRepo = _MockProfileRepo();
      safetyRepo = _MockSafetyRepo();
      authRepo = _MockAuthRepo();
      socket = _MockSocket();
      apiClient = _MockApiClient();
      voiceRecorder = _MockVoiceRecorderService();
      playerAdapter = _MockAudioPlayerAdapter();
      imagePicker = MockImagePickerPort();
      unauthorizedController = StreamController<String>.broadcast();
      wsController = StreamController<WsEvent>.broadcast();
      ampController = StreamController<double>.broadcast();
      autoStopController = StreamController<RecordedClip>.broadcast();
      posController = StreamController<Duration>.broadcast();
      durController = StreamController<Duration?>.broadcast();
      playerStateController = StreamController<PlayerState>.broadcast();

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

      when(() => voiceRecorder.amplitudeStream)
          .thenAnswer((_) => ampController.stream);
      when(() => voiceRecorder.autoStopClips)
          .thenAnswer((_) => autoStopController.stream);
      when(() => voiceRecorder.generateDemoVoiceClip()).thenReturn(
        const RecordedClip(
          base64Data: 'UklGRg==',
          mimeType: 'audio/wav',
          durationSec: 2,
        ),
      );
      when(() => voiceRecorder.dispose()).thenAnswer((_) async {});

      when(() => playerAdapter.positionStream)
          .thenAnswer((_) => posController.stream);
      when(() => playerAdapter.durationStream)
          .thenAnswer((_) => durController.stream);
      when(() => playerAdapter.playerStateStream)
          .thenAnswer((_) => playerStateController.stream);
      when(() => playerAdapter.dispose()).thenAnswer((_) async {});

      when(() => safetyRepo.fetchChallenge()).thenAnswer(
        (_) async => const SafetyChallengeResponse(
          challenge: SelfieChallenge(
            code: 'VICTORY_CHIN',
            label: 'Fais le signe V',
            tip: 'Bien éclairé',
          ),
          verified225: true,
          trustScore: 80,
          aiVisionEnabled: false,
          whatsappSimulator: true,
          breakdown: TrustBreakdown(base: 40, verified225: 25, voiceBio: 10),
        ),
      );
    });

    tearDown(() async {
      await unauthorizedController.close();
      await wsController.close();
      await ampController.close();
      await autoStopController.close();
      await posController.close();
      await durController.close();
      await playerStateController.close();
    });

    Future<ProviderContainer> setupAuthenticatedContainer(UserSelf user) async {
      when(() => authRepo.readStoredToken()).thenAnswer((_) async => 'jwt');
      when(() => authRepo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(user: user, meta: const AppMeta.fallback()),
      );
      final container = ProviderContainer(
        overrides: [
          profileRepositoryProvider.overrideWithValue(profileRepo),
          safetyRepositoryProvider.overrideWithValue(safetyRepo),
          authRepositoryProvider.overrideWithValue(authRepo),
          realtimeSocketProvider.overrideWithValue(socket),
          apiClientProvider.overrideWithValue(apiClient),
          voiceRecorderServiceProvider.overrideWithValue(voiceRecorder),
          audioPlayerAdapterProvider.overrideWithValue(playerAdapter),
          imagePickerPortProvider.overrideWithValue(imagePicker),
          authControllerProvider.overrideWith(
            () => AuthController(autoBootstrap: false),
          ),
        ],
      );
      await container.read(authControllerProvider.notifier).bootstrap();
      return container;
    }

    testWidgets('preserves M1 keys, renders profile on 320px viewport without overflow, and executes quick actions & forms', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final user = buildKouameUser(phoneVerified: false, trustScore: 80);
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      when(() => profileRepo.activateBoost()).thenAnswer(
        (_) async => user.copyWith(
          caurisBalance: 200,
          boostExpiresAt: '2026-11-29T20:00:00Z',
        ),
      );
      when(() => profileRepo.toggleIncognito()).thenAnswer(
        (_) async => user.copyWith(incognito: true, caurisBalance: 150),
      );
      when(() => profileRepo.uploadVoice(any())).thenAnswer(
        (_) async => VoiceUploadResponse(
          voiceNoteUrl: '/uploads/voices/demo.wav',
          voiceDurationSec: 2,
          trustScore: 80,
          user: user,
        ),
      );
      when(() => profileRepo.updateProfile(any()))
          .thenAnswer((_) async => user.copyWith(name: 'Kouamé B.'));
      when(
        () => profileRepo.changePassword(
          currentPassword: 'Password225!',
          newPassword: 'NewPassword225!',
        ),
      ).thenAnswer((_) async => 'Mot de passe modifié.');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify M1 compatibility keys & 320px overflow cleanliness
      expect(find.text('Kouamé, 29'), findsOneWidget);
      expect(find.text('Vérifié 225 • 80/100'), findsOneWidget);
      expect(
        find.byKey(const Key('profile_verify_whatsapp_button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      Future<void> scrollToKey(Key key) async {
        await tester.scrollUntilVisible(
          find.byKey(key),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
      }

      // Boost 24h confirmation
      await scrollToKey(const Key('profile_boost_button'));
      await tester.tap(find.byKey(const Key('profile_boost_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_confirm_boost_button')));
      await tester.pumpAndSettle();
      verify(() => profileRepo.activateBoost()).called(1);

      // Incognito Rule E5 warning confirmation for free user
      await scrollToKey(const Key('profile_incognito_button'));
      await tester.tap(find.byKey(const Key('profile_incognito_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('profile_confirm_incognito_button')),
      );
      await tester.pumpAndSettle();
      verify(() => profileRepo.toggleIncognito()).called(1);

      // Voice Bio demo button (demoEnabled == true)
      await scrollToKey(const Key('voice_bio_demo_button'));
      await tester.tap(find.byKey(const Key('voice_bio_demo_button')));
      await tester.pumpAndSettle();
      verify(() => profileRepo.uploadVoice(any())).called(1);

      // Profile save button
      await scrollToKey(const Key('profile_save_button'));
      await tester.tap(find.byKey(const Key('profile_save_button')));
      await tester.pumpAndSettle();
      verify(() => profileRepo.updateProfile(any())).called(1);

      // Change password form + verify M1 legal & logout keys
      await scrollToKey(const Key('change_password_current_field'));
      await tester.enterText(
        find.byKey(const Key('change_password_current_field')),
        'Password225!',
      );
      await tester.enterText(
        find.byKey(const Key('change_password_new_field')),
        'NewPassword225!',
      );
      await scrollToKey(const Key('change_password_submit_button'));
      await tester.tap(find.byKey(const Key('change_password_submit_button')));
      await tester.pumpAndSettle();
      verify(
        () => profileRepo.changePassword(
          currentPassword: 'Password225!',
          newPassword: 'NewPassword225!',
        ),
      ).called(1);

      await scrollToKey(const Key('profile_legal_tile'));
      expect(find.byKey(const Key('profile_legal_tile')), findsOneWidget);
      await scrollToKey(const Key('profile_logout_tile'));
      expect(find.byKey(const Key('profile_logout_tile')), findsOneWidget);
    });

    testWidgets('Delete account modal requires password and logs out', (tester) async {
      final user = buildKouameUser();
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      when(() => profileRepo.deleteAccount(password: 'Password225!'))
          .thenAnswer((_) async {});

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_delete_account_tile')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_delete_account_tile')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('delete_account_password_field')),
        'Password225!',
      );
      await tester.tap(find.byKey(const Key('delete_account_confirm_button')));
      await tester.pumpAndSettle();

      verify(() => profileRepo.deleteAccount(password: 'Password225!')).called(1);
      expect(
        container.read(authControllerProvider).status,
        AuthStatus.unauthenticated,
      );
    });

    testWidgets('Passeport Babi Rule E4 shows 200 Cauris confirmation on first activation and updates freely when already active', (tester) async {
      final user = buildKouameUser(passportActive: false, passportTargetCity: '');
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      final activeUser = buildKouameUser(
        passportActive: true,
        passportTargetCity: 'Paris',
        caurisBalance: 150,
      );
      when(() => profileRepo.updatePassport(any()))
          .thenAnswer((_) async => activeUser);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('passport_city_dropdown')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('passport_city_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paris').last);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('passport_save_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('passport_save_button')));
      await tester.pumpAndSettle();

      expect(find.text('Confirmation Passeport Babi'), findsOneWidget);
      await tester.tap(find.byKey(const Key('passport_confirm_cost_button')));
      await tester.pumpAndSettle();

      verify(() => profileRepo.updatePassport(any())).called(1);
      expect(
        container.read(authControllerProvider).user?.passportTargetCity,
        'Paris',
      );
    });

    testWidgets('autoStopClips does NOT trigger uploadVoice when VoiceBioStudioCard is not actively recording', (tester) async {
      final user = buildKouameUser();
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      autoStopController.add(
        const RecordedClip(
          base64Data: 'Y2hhdF92b2ljZQ==',
          mimeType: 'audio/mp4',
          durationSec: 60,
        ),
      );
      await tester.pumpAndSettle();

      verifyNever(() => profileRepo.uploadVoice(any()));
    });

    testWidgets('VoiceBioStudioCard disables record button while recorder.start is pending to prevent double-tap race', (tester) async {
      final user = buildKouameUser();
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      final startCompleter = Completer<void>();
      when(
        () => voiceRecorder.start(
          maxDuration: any(named: 'maxDuration'),
          onAutoStop: any(named: 'onAutoStop'),
        ),
      ).thenAnswer((_) => startCompleter.future);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('voice_bio_record_button')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('voice_bio_record_button')));
      await tester.pump();

      final buttonDuringStart = tester.widget<FilledButton>(
        find.byKey(const Key('voice_bio_record_button')),
      );
      expect(buttonDuringStart.onPressed, isNull);

      // Second tap while starting cannot invoke start() again
      await tester.tap(
        find.byKey(const Key('voice_bio_record_button')),
        warnIfMissed: false,
      );
      await tester.pump();

      verify(
        () => voiceRecorder.start(
          maxDuration: any(named: 'maxDuration'),
          onAutoStop: any(named: 'onAutoStop'),
        ),
      ).called(1);

      startCompleter.complete();
      await tester.pump();
      expect(find.text('Terminer l’enregistrement'), findsOneWidget);
    });

    testWidgets('external UserSelf updates sync tonight and passport fields without clobbering unsaved bio edits', (tester) async {
      final user = buildKouameUser(
        passportActive: false,
        passportTargetCity: '',
      ).copyWith(
        bio: 'Bio initiale',
        tonightAvailable: false,
        tonightMood: 'Café posé à Cocody Deux-Plateaux',
      );
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // User makes an unsaved bio edit in ProfileEditForm
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_bio_field')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('profile_bio_field')),
        'Ma bio en cours de rédaction',
      );
      await tester.pump();

      // External update changes tonightAvailable, tonightMood, and passport fields
      container.read(authControllerProvider.notifier).updateUser(
            user.copyWith(
              tonightAvailable: true,
              tonightMood: 'Sunset sur Rooftop Zone 4',
              passportActive: true,
              passportTargetCity: 'Grand-Bassam',
              passportArrivalDate: '2026-12-10',
              passportDepartureDate: '2026-12-20',
            ),
          );
      await tester.pumpAndSettle();

      // Unsaved bio edit is preserved
      final bioField = tester.widget<TextFormField>(
        find.byKey(const Key('profile_bio_field')),
      );
      expect(bioField.controller?.text, 'Ma bio en cours de rédaction');

      // Tonight switch & mood synced from external UserSelf update
      final tonightSwitch = tester.widget<SwitchListTile>(
        find.byKey(const Key('profile_tonight_switch')),
      );
      expect(tonightSwitch.value, isTrue);
      expect(find.text('Sunset sur Rooftop Zone 4'), findsOneWidget);

      // Passport fields synced from external UserSelf update
      await tester.scrollUntilVisible(
        find.byKey(const Key('passport_arrival_field')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Grand-Bassam'), findsOneWidget);
      final arrivalField = tester.widget<TextField>(
        find.byKey(const Key('passport_arrival_field')),
      );
      final departureField = tester.widget<TextField>(
        find.byKey(const Key('passport_departure_field')),
      );
      expect(arrivalField.controller?.text, '2026-12-10');
      expect(departureField.controller?.text, '2026-12-20');
    });

    testWidgets('ProfileEditForm shows visible error SnackBar on >2MB or invalid avatar and stays silent on cancel', (tester) async {
      final user = buildKouameUser();
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_upload_avatar_gallery_button')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // 1. Oversized (> 2 MB) avatar displays visible French error SnackBar
      when(
        () => imagePicker.pickImageBytes(
          source: ImageSource.gallery,
          maxWidth: 1080,
          maxHeight: 1080,
          imageQuality: 85,
          preferredCameraDevice: any(named: 'preferredCameraDevice'),
        ),
      ).thenAnswer(
        (_) async => validJpegBytes(length: ProfileController.maxAvatarBytes + 1),
      );

      await tester.tap(
        find.byKey(const Key('profile_upload_avatar_gallery_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Photo trop volumineuse (max 2 Mo).'), findsOneWidget);

      // Dismiss SnackBar before testing user cancellation
      ScaffoldMessenger.of(
        tester.element(find.byType(ProfileTabScreen)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      // 2. Cancelling picker (bytes == null) does NOT display any error SnackBar
      when(
        () => imagePicker.pickImageBytes(
          source: ImageSource.gallery,
          maxWidth: 1080,
          maxHeight: 1080,
          imageQuality: 85,
          preferredCameraDevice: any(named: 'preferredCameraDevice'),
        ),
      ).thenAnswer((_) async => null);

      await tester.tap(
        find.byKey(const Key('profile_upload_avatar_gallery_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      // 3. Invalid format displays visible error SnackBar
      when(
        () => imagePicker.pickImageBytes(
          source: ImageSource.gallery,
          maxWidth: 1080,
          maxHeight: 1080,
          imageQuality: 85,
          preferredCameraDevice: any(named: 'preferredCameraDevice'),
        ),
      ).thenAnswer((_) async => Uint8List(64));

      await tester.tap(
        find.byKey(const Key('profile_upload_avatar_gallery_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Format photo invalide (JPEG, PNG ou WebP uniquement).'),
        findsOneWidget,
      );
    });

    testWidgets('ProfileEditForm clears stale preset avatar when UserSelf.avatarUrl updates externally', (tester) async {
      final user = buildKouameUser().copyWith(
        avatarUrl: '/assets/profiles/kouame.jpg',
      );
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      ProfileUpdateRequest? capturedRequest;
      when(() => profileRepo.updateProfile(any())).thenAnswer((invocation) async {
        capturedRequest =
            invocation.positionalArguments.first as ProfileUpdateRequest;
        return user.copyWith(avatarUrl: '/uploads/avatars/real_selfie_avatar.jpg');
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // External update changes avatarUrl from preset to uploaded selfie avatar
      container.read(authControllerProvider.notifier).updateUser(
            user.copyWith(avatarUrl: '/uploads/avatars/real_selfie_avatar.jpg'),
          );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_save_button')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_save_button')));
      await tester.pumpAndSettle();

      expect(capturedRequest, isNotNull);
      expect(capturedRequest!.avatarUrl, isNull);
    });

    testWidgets('VoiceBioStudioCard disables record and demo buttons while recorder.stop is in-flight', (tester) async {
      final user = buildKouameUser();
      final container = await setupAuthenticatedContainer(user);
      addTearDown(container.dispose);

      final stopCompleter = Completer<RecordedClip?>();
      when(
        () => voiceRecorder.start(
          maxDuration: any(named: 'maxDuration'),
          onAutoStop: any(named: 'onAutoStop'),
        ),
      ).thenAnswer((_) async {});
      when(() => voiceRecorder.stop()).thenAnswer((_) => stopCompleter.future);
      when(() => profileRepo.uploadVoice(any())).thenAnswer(
        (_) async => VoiceUploadResponse(
          voiceNoteUrl: '/uploads/voices/new_bio.m4a',
          voiceDurationSec: 3,
          trustScore: 80,
          user: user.copyWith(
            voiceNoteUrl: '/uploads/voices/new_bio.m4a',
            voiceDurationSec: 3,
          ),
        ),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: ProfileTabScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('voice_bio_record_button')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Start recording
      await tester.tap(find.byKey(const Key('voice_bio_record_button')));
      await tester.pump();
      expect(find.text('Terminer l’enregistrement'), findsOneWidget);

      // Tap stop — recorder.stop() stays in-flight
      await tester.tap(find.byKey(const Key('voice_bio_record_button')));
      await tester.pump();

      final recordButtonDuringStop = tester.widget<FilledButton>(
        find.byKey(const Key('voice_bio_record_button')),
      );
      final demoButtonDuringStop = tester.widget<OutlinedButton>(
        find.byKey(const Key('voice_bio_demo_button')),
      );
      expect(recordButtonDuringStop.onPressed, isNull);
      expect(demoButtonDuringStop.onPressed, isNull);

      // Rapid taps during in-flight stop cannot invoke start() again or upload demo
      await tester.tap(
        find.byKey(const Key('voice_bio_record_button')),
        warnIfMissed: false,
      );
      await tester.tap(
        find.byKey(const Key('voice_bio_demo_button')),
        warnIfMissed: false,
      );
      await tester.pump();

      verify(
        () => voiceRecorder.start(
          maxDuration: any(named: 'maxDuration'),
          onAutoStop: any(named: 'onAutoStop'),
        ),
      ).called(1);
      verifyNever(() => voiceRecorder.generateDemoVoiceClip());

      // Complete stop & upload
      stopCompleter.complete(
        const RecordedClip(
          base64Data: 'AAAA',
          mimeType: 'audio/mp4',
          durationSec: 3,
        ),
      );
      await tester.pumpAndSettle();

      verify(() => profileRepo.uploadVoice(any())).called(1);
      final recordButtonAfterStop = tester.widget<FilledButton>(
        find.byKey(const Key('voice_bio_record_button')),
      );
      final demoButtonAfterStop = tester.widget<OutlinedButton>(
        find.byKey(const Key('voice_bio_demo_button')),
      );
      expect(recordButtonAfterStop.onPressed, isNotNull);
      expect(demoButtonAfterStop.onPressed, isNotNull);
    });
  });
}
