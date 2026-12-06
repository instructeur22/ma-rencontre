import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/auth/presentation/screens/welcome_auth_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

import '../test_fixtures.dart';

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockSocket extends Mock implements RealtimeSocket {}

class _MockApiClient extends Mock implements AkwabaApiClient {}

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initialState, {this.onDemo, this.onLogin})
      : super(autoBootstrap: false);

  final AuthState _initialState;
  final Future<UserSelf> Function(String persona)? onDemo;
  final Future<UserSelf> Function(String email, String password)? onLogin;

  @override
  AuthState build() => _initialState;

  @override
  Future<UserSelf> demoLogin(String persona) async {
    if (onDemo != null) {
      return onDemo!(persona);
    }
    return buildKouameUser();
  }

  @override
  Future<UserSelf> login({
    required String email,
    required String password,
  }) async {
    if (onLogin != null) {
      return onLogin!(email, password);
    }
    return buildKouameUser();
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildApp({
    required AuthState initialState,
    Future<UserSelf> Function(String persona)? onDemo,
    Future<UserSelf> Function(String email, String password)? onLogin,
  }) {
    final router = GoRouter(
      initialLocation: '/auth',
      routes: <RouteBase>[
        GoRoute(
          path: '/auth',
          builder: (_, _) => const WelcomeAuthScreen(),
        ),
        GoRoute(
          path: '/auth/forgot-password',
          builder: (_, state) => Scaffold(
            body: Text('Forgot:${state.extra}'),
          ),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(_MockAuthRepo()),
        realtimeSocketProvider.overrideWithValue(_MockSocket()),
        apiClientProvider.overrideWithValue(_MockApiClient()),
        authControllerProvider.overrideWith(
          () => _FakeAuthController(
            initialState,
            onDemo: onDemo,
            onLogin: onLogin,
          ),
        ),
      ],
      child: MaterialApp.router(
        theme: AkwabaTheme.light(useGoogleFonts: false),
        routerConfig: router,
      ),
    );
  }

  group('WelcomeAuthScreen', () {
    testWidgets('shows French editorial copy, SandboxStatusPill, and demo buttons when demoEnabled', (tester) async {
      String? tappedPersona;
      await tester.pumpWidget(
        buildApp(
          initialState: const AuthState(
            status: AuthStatus.unauthenticated,
            publicConfig: demoEnabledConfig,
            health: onlineHealthStatus,
          ),
          onDemo: (persona) async {
            tappedPersona = persona;
            return buildKouameUser();
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Des rencontres sincères, pensées pour Abidjan et la diaspora.',
        ),
        findsOneWidget,
      );
      expect(find.text('Bouclier Babi Anti-Brouteurs'), findsOneWidget);
      expect(find.textContaining('Sandbox Render • En ligne'), findsOneWidget);
      expect(find.byKey(const Key('demo_entry_box')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('demo_aya_button')));
      await tester.tap(find.byKey(const Key('demo_aya_button')));
      await tester.pumpAndSettle();
      expect(tappedPersona, 'aya');
      expect(find.text('Akwaba Aya !'), findsOneWidget);
    });

    testWidgets('hides demo buttons when demoEnabled is false and submits login form', (tester) async {
      String? submittedEmail;
      String? submittedPassword;

      await tester.pumpWidget(
        buildApp(
          initialState: const AuthState(
            status: AuthStatus.unauthenticated,
            publicConfig: PublicConfig.defaults(),
          ),
          onLogin: (email, password) async {
            submittedEmail = email;
            submittedPassword = password;
            return buildKouameUser();
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('demo_entry_box')), findsNothing);
      expect(
        find.text('Serveur en veille / hors ligne — Réessayer'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'invalid-email',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Adresse email invalide.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'aya@akwaba.ci',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Secret225!',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(submittedEmail, 'aya@akwaba.ci');
      expect(submittedPassword, 'Secret225!');
    });

    testWidgets('switches to Register tab and navigates to Forgot Password', (tester) async {
      await tester.pumpWidget(
        buildApp(
          initialState: const AuthState(
            status: AuthStatus.unauthenticated,
            publicConfig: demoEnabledConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('forgot_password_link')));
      await tester.tap(find.byKey(const Key('forgot_password_link')));
      await tester.pumpAndSettle();
      expect(find.text('Forgot:kouame@akwaba.ci'), findsOneWidget);

      await tester.pumpWidget(
        buildApp(
          initialState: const AuthState(
            status: AuthStatus.unauthenticated,
            publicConfig: demoEnabledConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Créer un compte (18+)'));
      await tester.tap(find.text('Créer un compte (18+)'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('register_submit_button')), findsOneWidget);
    });
  });
}
