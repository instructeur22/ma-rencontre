import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/auth/presentation/screens/whatsapp_otp_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

import '../test_fixtures.dart';

class _MockAuthRepo extends Mock implements AuthRepository {}

class _TestAuthController extends AuthController {
  _TestAuthController(this._initialState) : super(autoBootstrap: false);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('WhatsAppOtpScreen', () {
    late _MockAuthRepo repo;

    setUp(() {
      repo = _MockAuthRepo();
    });

    Widget buildScreen({required UserSelf user}) {
      final router = GoRouter(
        initialLocation: '/home',
        routes: <RouteBase>[
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('ProfileHome')),
            routes: <RouteBase>[
              GoRoute(
                path: 'otp',
                builder: (_, _) => const WhatsAppOtpScreen(),
              ),
            ],
          ),
        ],
      );
      router.go('/home/otp');

      return ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          authControllerProvider.overrideWith(
            () => _TestAuthController(
              AuthState(status: AuthStatus.authenticated, user: user),
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: AkwabaTheme.light(useGoogleFonts: false),
          routerConfig: router,
        ),
      );
    }

    testWidgets('requests OTP, shows simulator banner with autofill, verifies 6-digit code and updates user', (tester) async {
      final initialUser = buildKouameUser(phoneVerified: false, trustScore: 80);
      final verifiedUser = buildKouameUser(phoneVerified: true, trustScore: 95);

      when(() => repo.requestPhoneOtp('+2250708112233')).thenAnswer(
        (_) async => const OtpRequestResponse(
          challengeId: 'otp_1',
          phone: '+2250708112233',
          channel: 'whatsapp',
          provider: 'whatsapp_local_simulator',
          simulated: true,
          expiresInSec: 300,
          message: 'Code généré',
          devOtpCode: '482910',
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

      await tester.pumpWidget(buildScreen(user: initialUser));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('otp_phone_field')),
        '07 08 11 22 33',
      );
      await tester.tap(find.byKey(const Key('otp_send_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('otp_dev_banner')), findsOneWidget);
      expect(
        find.text('Mode simulateur local — Code OTP WhatsApp : 482910'),
        findsOneWidget,
      );
      expect(find.textContaining('Réessayer dans '), findsOneWidget);

      await tester.tap(find.byKey(const Key('otp_autofill_button')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('otp_verify_button')));
      await tester.tap(find.byKey(const Key('otp_verify_button')));
      await tester.pumpAndSettle();

      verify(
        () => repo.verifyPhoneOtp(phone: '+2250708112233', code: '482910'),
      ).called(1);
      expect(
        find.text('Numéro WhatsApp vérifié ! Score de confiance : 95/100'),
        findsOneWidget,
      );
    });

    testWidgets('handles 429 OTP_COOLDOWN with retryAfterSec countdown', (tester) async {
      final initialUser = buildKouameUser(phoneVerified: false, trustScore: 80);

      when(() => repo.requestPhoneOtp('+2250708112233')).thenThrow(
        const ApiException(
          statusCode: 429,
          code: 'OTP_COOLDOWN',
          message: 'Veuillez patienter avant de renvoyer un code.',
          retryAfterSec: 12,
        ),
      );

      await tester.pumpWidget(buildScreen(user: initialUser));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('otp_send_button')));
      await tester.pump();

      expect(
        find.text('Veuillez patienter avant de renvoyer un code.'),
        findsOneWidget,
      );
      expect(find.text('Réessayer dans 12s'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('otp_send_button')),
      );
      expect(button.onPressed, isNull);
    });
  });
}
