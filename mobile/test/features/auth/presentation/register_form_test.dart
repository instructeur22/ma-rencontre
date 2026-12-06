import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/presentation/widgets/register_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../test_fixtures.dart';

class _RecordingAuthController extends AuthController {
  _RecordingAuthController() : super(autoBootstrap: false);

  RegisterRequest? lastRequest;

  @override
  AuthState build() => const AuthState(
        status: AuthStatus.unauthenticated,
        meta: AppMeta.fallback(),
      );

  @override
  Future<UserSelf> register(RegisterRequest request) async {
    lastRequest = request;
    return buildKouameUser();
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('RegisterForm', () {
    testWidgets('validates 18+ age, phone, password, CGU checkbox, and submits normalized payload', (tester) async {
      late _RecordingAuthController controller;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(() {
              controller = _RecordingAuthController();
              return controller;
            }),
          ],
          child: MaterialApp(
            theme: AkwabaTheme.light(useGoogleFonts: false),
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: RegisterForm(),
              ),
            ),
          ),
        ),
      );

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Saliou');
      await tester.enterText(find.byKey(const Key('register_age_field')), '17');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'saliou@akwaba.ci');
      await tester.enterText(find.byKey(const Key('register_phone_field')), '123');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'short');

      await tester.ensureVisible(find.byKey(const Key('register_submit_button')));
      await tester.tap(find.byKey(const Key('register_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('18+ requis'), findsOneWidget);
      expect(
        find.text(
          'Numéro WhatsApp invalide (format attendu : +2250700000000 ou 0700000000).',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Le mot de passe doit contenir au moins 8 caractères.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Vous devez accepter les CGU'),
        findsOneWidget,
      );
      expect(controller.lastRequest, isNull);

      // Fix fields and check terms
      await tester.enterText(find.byKey(const Key('register_age_field')), '27');
      await tester.enterText(
        find.byKey(const Key('register_phone_field')),
        '07 08 11 22 33',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_field')),
        'Akwaba225!',
      );
      await tester.enterText(
        find.byKey(const Key('register_referral_field')),
        'AKW-AYA225',
      );

      await tester.ensureVisible(find.byKey(const Key('register_terms_checkbox')));
      await tester.tap(find.byKey(const Key('register_terms_checkbox')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('register_submit_button')));
      await tester.tap(find.byKey(const Key('register_submit_button')));
      await tester.pumpAndSettle();

      expect(controller.lastRequest, isNotNull);
      expect(controller.lastRequest!.phone, '+2250708112233');
      expect(controller.lastRequest!.city, 'Abidjan');
      expect(controller.lastRequest!.acceptedTerms, isTrue);
      expect(controller.lastRequest!.referralCodeUsed, 'AKW-AYA225');
      expect(
        find.text('Bienvenue sur AKWABA ! +50 Cauris offerts.'),
        findsOneWidget,
      );
    });
  });
}
