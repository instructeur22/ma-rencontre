import 'dart:async';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../test_fixtures.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockRealtimeSocket extends Mock implements RealtimeSocket {}

class MockAkwabaApiClient extends Mock implements AkwabaApiClient {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const RegisterRequest(
        email: 'a@b.ci',
        password: 'Password225!',
        name: 'Aya',
        age: 25,
        gender: 'woman',
        lookingFor: 'men',
        commune: 'Cocody • Riviera',
        city: 'Abidjan',
        intention: 'Relation sérieuse',
        phone: '+2250708112233',
        acceptedTerms: true,
      ),
    );
  });

  group('AuthController', () {
    late MockAuthRepository repo;
    late MockRealtimeSocket socket;
    late MockAkwabaApiClient apiClient;
    late StreamController<String> unauthorizedController;
    late StreamController<WsEvent> wsEventsController;

    setUp(() {
      repo = MockAuthRepository();
      socket = MockRealtimeSocket();
      apiClient = MockAkwabaApiClient();
      unauthorizedController = StreamController<String>.broadcast();
      wsEventsController = StreamController<WsEvent>.broadcast();

      when(() => apiClient.onUnauthorized)
          .thenAnswer((_) => unauthorizedController.stream);
      when(() => socket.events).thenAnswer((_) => wsEventsController.stream);
      when(() => socket.connect()).thenAnswer((_) async {});
      when(() => socket.disconnect()).thenAnswer((_) async {});
      when(() => repo.clearStoredToken()).thenAnswer((_) async {});
      when(() => repo.fetchPublicConfig())
          .thenAnswer((_) async => demoEnabledConfig);
      when(() => repo.fetchHealth())
          .thenAnswer((_) async => onlineHealthStatus);
    });

    tearDown(() async {
      await unauthorizedController.close();
      await wsEventsController.close();
    });

    ProviderContainer createContainer({bool autoBootstrap = false}) {
      return ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          realtimeSocketProvider.overrideWithValue(socket),
          apiClientProvider.overrideWithValue(apiClient),
          authControllerProvider.overrideWith(
            () => AuthController(autoBootstrap: autoBootstrap),
          ),
        ],
      );
    }

    test('bootstrap without stored token transitions to unauthenticated', () async {
      when(() => repo.readStoredToken()).thenAnswer((_) async => null);

      final container = createContainer();
      addTearDown(container.dispose);

      expect(
        container.read(authControllerProvider).status,
        AuthStatus.initializing,
      );

      await container.read(authControllerProvider.notifier).bootstrap();
      final state = container.read(authControllerProvider);
      expect(state.status, AuthStatus.unauthenticated);
      expect(state.publicConfig.demoEnabled, isTrue);
      expect(state.health?.success, isTrue);
      verifyNever(() => socket.connect());
    });

    test('bootstrap with valid token authenticates and connects RealtimeSocket', () async {
      final user = buildKouameUser();
      when(() => repo.readStoredToken()).thenAnswer((_) async => 'jwt_valid');
      when(() => repo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(user: user, meta: const AppMeta.fallback()),
      );

      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(authControllerProvider.notifier).bootstrap();
      final state = container.read(authControllerProvider);
      expect(state.status, AuthStatus.authenticated);
      expect(state.user?.id, 'usr_kouame');
      verify(() => socket.connect()).called(1);
    });

    test('bootstrap with 401 clears stored token and sets unauthenticated', () async {
      when(() => repo.readStoredToken()).thenAnswer((_) async => 'jwt_expired');
      when(() => repo.fetchMe()).thenThrow(
        const ApiException(
          statusCode: 401,
          code: 'INVALID_TOKEN',
          message: 'Session expirée',
        ),
      );

      final container = createContainer();
      addTearDown(container.dispose);

      await container.read(authControllerProvider.notifier).bootstrap();
      final state = container.read(authControllerProvider);
      expect(state.status, AuthStatus.unauthenticated);
      expect(state.user, isNull);
      verify(() => repo.clearStoredToken()).called(1);
    });

    test('login, register, demoLogin, verifyPhoneOtp, and logout update state and WS', () async {
      final unverifiedUser = buildKouameUser(phoneVerified: false, trustScore: 80);
      final verifiedUser = buildKouameUser(phoneVerified: true, trustScore: 95);

      when(
        () => repo.login(email: 'kouame@akwaba.ci', password: 'Password225!'),
      ).thenAnswer(
        (_) async => AuthResult(token: 'jwt_1', user: unverifiedUser),
      );
      when(() => repo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(
          user: unverifiedUser,
          meta: const AppMeta.fallback(),
        ),
      );
      when(
        () => repo.verifyPhoneOtp(phone: '+2250708112233', code: '482910'),
      ).thenAnswer(
        (_) async => OtpVerifyResponse(
          phone: '+2250708112233',
          phoneVerified: true,
          channel: 'whatsapp',
          trustScore: 95,
          user: verifiedUser,
        ),
      );
      when(() => repo.demoLogin('aya')).thenAnswer(
        (_) async => AuthResult(token: 'jwt_aya', user: verifiedUser),
      );
      when(() => repo.register(any())).thenAnswer(
        (_) async => AuthResult(token: 'jwt_reg', user: verifiedUser),
      );

      final container = createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(authControllerProvider.notifier);

      await notifier.login(
        email: 'kouame@akwaba.ci',
        password: 'Password225!',
      );
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);
      verify(() => socket.connect()).called(1);

      await notifier.verifyPhoneOtp(
        phone: '+2250708112233',
        code: '482910',
      );
      expect(container.read(authControllerProvider).user?.phoneVerified, isTrue);
      expect(container.read(authControllerProvider).user?.trustScore, 95);

      await notifier.logout();
      expect(container.read(authControllerProvider).status, AuthStatus.unauthenticated);
      verify(() => repo.clearStoredToken()).called(1);
      verify(() => socket.disconnect()).called(1);

      await notifier.demoLogin('aya');
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      await notifier.register(
        const RegisterRequest(
          email: 'saliou@akwaba.ci',
          password: 'Password225!',
          name: 'Saliou',
          age: 27,
          gender: 'man',
          lookingFor: 'women',
          commune: 'Cocody • Riviera',
          city: 'Abidjan',
          intention: 'Relation sérieuse',
          phone: '+2250708112233',
          acceptedTerms: true,
        ),
      );
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);
    });

    test('handleUnauthorizedErrorCode only logs out on session errors, never INVALID_PASSWORD', () async {
      final user = buildKouameUser();
      when(() => repo.demoLogin('kouame')).thenAnswer(
        (_) async => AuthResult(token: 'jwt_k', user: user),
      );
      when(() => repo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(user: user, meta: const AppMeta.fallback()),
      );

      final container = createContainer();
      addTearDown(container.dispose);
      final notifier = container.read(authControllerProvider.notifier);

      await notifier.demoLogin('kouame');
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      await notifier.handleUnauthorizedErrorCode('INVALID_PASSWORD');
      await notifier.handleUnauthorizedErrorCode('INVALID_CREDENTIALS');
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);
      verifyNever(() => repo.clearStoredToken());

      await notifier.handleUnauthorizedErrorCode('INVALID_TOKEN');
      final after = container.read(authControllerProvider);
      expect(after.status, AuthStatus.unauthenticated);
      expect(after.sessionExpiredNotice, isTrue);
      verify(() => repo.clearStoredToken()).called(1);
    });

    test('WsAccountTerminated event triggers logout with sessionExpiredNotice', () async {
      final user = buildKouameUser();
      when(() => repo.demoLogin('kouame')).thenAnswer(
        (_) async => AuthResult(token: 'jwt_k', user: user),
      );
      when(() => repo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(user: user, meta: const AppMeta.fallback()),
      );

      final container = createContainer();
      addTearDown(container.dispose);
      await container.read(authControllerProvider.notifier).demoLogin('kouame');

      wsEventsController.add(const WsAccountTerminated());
      await Future<void>.delayed(Duration.zero);

      final state = container.read(authControllerProvider);
      expect(state.status, AuthStatus.unauthenticated);
      expect(state.sessionExpiredNotice, isTrue);
    });
  });
}
