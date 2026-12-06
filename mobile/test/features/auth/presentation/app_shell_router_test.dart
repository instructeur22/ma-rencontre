import 'dart:async';

import 'package:akwaba_mobile/app/app.dart';
import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/chat/presentation/screens/chat_tab_screen.dart';
import 'package:akwaba_mobile/features/dates/presentation/screens/dates_tab_screen.dart';
import 'package:akwaba_mobile/features/discover/presentation/screens/discover_tab_screen.dart';
import 'package:akwaba_mobile/features/likes/presentation/screens/likes_tab_screen.dart';
import 'package:akwaba_mobile/features/payments/presentation/screens/wallet_tab_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

import '../test_fixtures.dart';

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockSocket extends Mock implements RealtimeSocket {}

class _MockApiClient extends Mock implements AkwabaApiClient {}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('App Shell & GoRouter', () {
    late _MockAuthRepo repo;
    late _MockSocket socket;
    late _MockApiClient apiClient;
    late StreamController<String> unauthorizedController;
    late StreamController<ApiException> caurisController;
    late StreamController<WsEvent> wsController;

    setUp(() {
      repo = _MockAuthRepo();
      socket = _MockSocket();
      apiClient = _MockApiClient();
      unauthorizedController = StreamController<String>.broadcast();
      caurisController = StreamController<ApiException>.broadcast();
      wsController = StreamController<WsEvent>.broadcast();

      when(() => apiClient.onUnauthorized)
          .thenAnswer((_) => unauthorizedController.stream);
      when(() => apiClient.onInsufficientCauris)
          .thenAnswer((_) => caurisController.stream);
      when(() => socket.events).thenAnswer((_) => wsController.stream);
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
      await caurisController.close();
      await wsController.close();
    });

    testWidgets('redirects unauthenticated to /auth, authenticates to 6-tab shell, and logs out from Profil', (tester) async {
      final unverifiedUser = buildKouameUser(
        phoneVerified: false,
        trustScore: 80,
      );
      when(() => repo.readStoredToken()).thenAnswer((_) async => null);
      when(() => repo.demoLogin('kouame')).thenAnswer(
        (_) async => AuthResult(token: 'jwt_k', user: unverifiedUser),
      );
      when(() => repo.fetchMe()).thenAnswer(
        (_) async => AuthMeResult(
          user: unverifiedUser,
          meta: const AppMeta.fallback(),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(repo),
            realtimeSocketProvider.overrideWithValue(socket),
            apiClientProvider.overrideWithValue(apiClient),
          ],
          child: const AkwabaApp(useGoogleFonts: false),
        ),
      );

      await tester.pumpAndSettle();

      // Unauthenticated user is redirected to WelcomeAuthScreen (/auth)
      expect(
        find.text(
          'Des rencontres sincères, pensées pour Abidjan et la diaspora.',
        ),
        findsOneWidget,
      );

      // Login via demo button -> redirects to /discover inside 6-tab shell
      await tester.ensureVisible(find.byKey(const Key('demo_kouame_button')));
      await tester.tap(find.byKey(const Key('demo_kouame_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DiscoverTabScreen), findsOneWidget);
      expect(find.text('350 Cauris'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      // Verify all 6 French navigation tabs
      for (final label in const <String>[
        'Découvrir',
        'Safe Dates',
        'Matchs',
        'Salon',
        'Cauris',
        'Profil',
      ]) {
        expect(find.text(label), findsOneWidget);
      }

      await tester.tap(find.text('Safe Dates'));
      await tester.pumpAndSettle();
      expect(find.byType(DatesTabScreen), findsOneWidget);

      await tester.tap(find.text('Matchs'));
      await tester.pumpAndSettle();
      expect(find.byType(LikesTabScreen), findsOneWidget);

      await tester.tap(find.text('Salon'));
      await tester.pumpAndSettle();
      expect(find.byType(ChatTabScreen), findsOneWidget);

      await tester.tap(find.text('Cauris'));
      await tester.pumpAndSettle();
      expect(find.byType(WalletTabScreen), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Kouamé, 29'), findsOneWidget);
      expect(find.text('Vérifié 225 • 80/100'), findsOneWidget);
      expect(
        find.byKey(const Key('profile_verify_whatsapp_button')),
        findsOneWidget,
      );

      // Open LegalModal from Profil tab
      await tester.ensureVisible(find.byKey(const Key('profile_legal_tile')));
      await tester.tap(find.byKey(const Key('profile_legal_tile')));
      await tester.pumpAndSettle();
      expect(find.text('CGU & Politique de confidentialité'), findsOneWidget);
      await tester.ensureVisible(find.text('Compris'));
      await tester.tap(find.text('Compris'));
      await tester.pumpAndSettle();

      // Open /auth/otp from Profil tab
      await tester.ensureVisible(
        find.byKey(const Key('profile_verify_whatsapp_button')),
      );
      await tester.tap(find.byKey(const Key('profile_verify_whatsapp_button')));
      await tester.pumpAndSettle();
      expect(find.text('Vérification WhatsApp OTP'), findsOneWidget);

      // Return to Profil and logout
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('profile_logout_tile')));
      await tester.tap(find.byKey(const Key('profile_logout_tile')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Des rencontres sincères, pensées pour Abidjan et la diaspora.',
        ),
        findsOneWidget,
      );
      verify(() => socket.disconnect()).called(1);
    });
  });
}
