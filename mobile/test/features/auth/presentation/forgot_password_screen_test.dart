import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepo extends Mock implements AuthRepository {}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ForgotPasswordScreen', () {
    late _MockAuthRepo repo;

    setUp(() {
      repo = _MockAuthRepo();
    });

    Widget buildApp() {
      final router = GoRouter(
        initialLocation: '/auth/forgot-password',
        routes: <RouteBase>[
          GoRoute(
            path: '/auth',
            builder: (_, _) => const Scaffold(body: Text('AuthScreen')),
          ),
          GoRoute(
            path: '/auth/forgot-password',
            builder: (_, _) => const ForgotPasswordScreen(
              initialIdentifier: 'kouame@akwaba.ci',
            ),
          ),
        ],
      );

      return ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(
          theme: AkwabaTheme.light(useGoogleFonts: false),
          routerConfig: router,
        ),
      );
    }

    testWidgets('requests reset code, shows simulator banner, validates password length, and confirms', (tester) async {
      when(() => repo.requestPasswordReset('kouame@akwaba.ci')).thenAnswer(
        (_) async => const PasswordResetRequestResponse(
          sent: true,
          channel: 'whatsapp',
          provider: 'whatsapp_local_simulator',
          simulated: true,
          expiresInSec: 600,
          message: 'Code envoyé',
          devResetCode: '778899',
        ),
      );
      when(
        () => repo.confirmPasswordReset(
          identifier: 'kouame@akwaba.ci',
          code: '778899',
          newPassword: 'NewPassword225!',
        ),
      ).thenAnswer(
        (_) async => const PasswordResetConfirmResponse(
          reset: true,
          message: 'Mot de passe mis à jour avec succès.',
        ),
      );

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('forgot_request_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('forgot_status_banner')), findsOneWidget);
      expect(
        find.text('Simulateur local — Code de réinitialisation : 778899'),
        findsOneWidget,
      );

      // Short password validation
      await tester.enterText(
        find.byKey(const Key('forgot_code_field')),
        '778899',
      );
      await tester.enterText(
        find.byKey(const Key('forgot_new_password_field')),
        '1234',
      );
      await tester.ensureVisible(find.byKey(const Key('forgot_confirm_button')));
      await tester.tap(find.byKey(const Key('forgot_confirm_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Le nouveau mot de passe doit contenir au moins 8 caractères.'),
        findsOneWidget,
      );

      // Valid confirmation
      await tester.enterText(
        find.byKey(const Key('forgot_new_password_field')),
        'NewPassword225!',
      );
      await tester.tap(find.byKey(const Key('forgot_confirm_button')));
      await tester.pumpAndSettle();

      verify(
        () => repo.confirmPasswordReset(
          identifier: 'kouame@akwaba.ci',
          code: '778899',
          newPassword: 'NewPassword225!',
        ),
      ).called(1);
      expect(find.text('AuthScreen'), findsOneWidget);
    });
  });
}
