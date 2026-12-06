import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/core/widgets/akwaba_logo.dart';
import 'package:akwaba_mobile/core/widgets/legal_modal.dart';
import 'package:akwaba_mobile/core/widgets/trust_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: AkwabaTheme.light(useGoogleFonts: false),
      home: Scaffold(body: child),
    );
  }

  group('Core widgets', () {
    testWidgets('AkwabaLogo shows wordmark and optional tag', (tester) async {
      await tester.pumpWidget(wrap(const AkwabaLogo()));
      expect(find.text('AKWABA'), findsOneWidget);
      expect(find.text("Côte d'Ivoire & Diaspora"), findsOneWidget);

      await tester.pumpWidget(wrap(const AkwabaLogo(showTag: false)));
      expect(find.text('AKWABA'), findsOneWidget);
      expect(find.text("Côte d'Ivoire & Diaspora"), findsNothing);
    });

    testWidgets('TrustBadge distinguishes Vérifié 225 and Membre', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const TrustBadge(
            verified225: true,
            trustScore: 95,
            onlineStatus: true,
          ),
        ),
      );
      expect(find.text('Vérifié 225 • 95/100'), findsOneWidget);
      expect(find.byIcon(Icons.verified_user_outlined), findsOneWidget);

      await tester.pumpWidget(
        wrap(const TrustBadge(verified225: false, trustScore: 55)),
      );
      expect(find.text('Membre • 55/100'), findsOneWidget);
      expect(find.byIcon(Icons.verified_user_outlined), findsNothing);
    });

    testWidgets('LegalModal displays 4 ARTCI/RGPD points and closes on Compris', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showLegalModal(context),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('CGU & Politique de confidentialité'), findsOneWidget);
      expect(find.textContaining('Loi ivoirienne n°2013-450'), findsOneWidget);
      expect(find.textContaining('ARTCI'), findsWidgets);
      expect(find.textContaining('RGPD'), findsWidgets);

      await tester.ensureVisible(find.text('Compris'));
      await tester.tap(find.text('Compris'));
      await tester.pumpAndSettle();
      expect(find.text('CGU & Politique de confidentialité'), findsNothing);
    });
  });
}
