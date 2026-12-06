import 'dart:async';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/payments/payments.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../payment_fixtures.dart';

class _MockWalletRepo extends Mock implements WalletRepository {}

class _MockBillingPort extends Mock implements DigitalStoreBillingPort {}

class _MockRealtimeSocket extends Mock implements RealtimeSocket {}

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockApiClient extends Mock implements AkwabaApiClient {}

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initialState) : super(autoBootstrap: false);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;

  @override
  Future<void> refreshMe() async {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('WalletTabScreen', () {
    late _MockWalletRepo walletRepo;
    late _MockBillingPort billingPort;
    late _MockRealtimeSocket socket;
    late StreamController<WsEvent> wsController;
    late StreamController<StorePurchaseUpdate> iapController;
    late bool externalBrowserOpened;

    setUp(() {
      walletRepo = _MockWalletRepo();
      billingPort = _MockBillingPort();
      socket = _MockRealtimeSocket();
      wsController = StreamController<WsEvent>.broadcast();
      iapController = StreamController<StorePurchaseUpdate>.broadcast();
      externalBrowserOpened = false;

      when(() => socket.events).thenAnswer((_) => wsController.stream);
      when(() => billingPort.updates).thenAnswer((_) => iapController.stream);
      when(() => billingPort.getCapabilities()).thenAnswer(
        (_) async => const StoreBillingCapabilities(
          storeAvailable: false,
          platformLabel: 'Google Play Billing',
          receiptVerificationConfigured: false,
          statusMessage:
              'Store natif détecté. Les 6 SKU AKWABA sont configurés et prêts pour la synchronisation reçus (/payments/iap/verify).',
          configuredSkus: IapBillingAdapter.defaultAkwabaSkus,
        ),
      );
      when(
        () => billingPort.restorePurchases(
          applicationUserName: any(named: 'applicationUserName'),
        ),
      ).thenAnswer((_) async {});
      when(() => walletRepo.getCatalog())
          .thenAnswer((_) async => buildSampleCatalog());
      when(() => walletRepo.getWallet())
          .thenAnswer((_) async => buildSampleWallet(caurisBalance: 350));
    });

    tearDown(() async {
      await wsController.close();
      await iapController.close();
    });

    Widget buildTestApp({
      PublicConfig publicConfig = demoEnabledConfig,
      UserSelf? user,
    }) {
      final activeUser = user ?? buildKouameUser(caurisBalance: 350);
      final launcher = GeniusPayCheckoutLauncher(
        geniusPayOpener: (_) async {
          externalBrowserOpened = true;
          return true;
        },
        webViewBuilder: ({
          required String checkoutUrl,
          required String reference,
          required void Function(String redirectUrl) onRedirectDetected,
          required void Function(String errorMessage) onWebError,
        }) {
          return Container(
            key: const Key('fake_geniuspay_webview'),
            alignment: Alignment.center,
            child: Text('WebView:$reference'),
          );
        },
      );

      return ProviderScope(
        overrides: [
          walletRepositoryProvider.overrideWithValue(walletRepo),
          digitalStoreBillingProvider.overrideWithValue(billingPort),
          realtimeSocketProvider.overrideWithValue(socket),
          geniusPayCheckoutLauncherProvider.overrideWithValue(launcher),
          authRepositoryProvider.overrideWithValue(_MockAuthRepo()),
          apiClientProvider.overrideWithValue(_MockApiClient()),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(
              AuthState(
                status: AuthStatus.authenticated,
                user: activeUser,
                publicConfig: publicConfig,
              ),
            ),
          ),
          walletControllerProvider.overrideWith(
            () => WalletController(
              autoLoad: true,
              utcClock: () => DateTime.utc(2026, 11, 28, 12),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AkwabaTheme.light(useGoogleFonts: false),
          home: const Scaffold(body: WalletTabScreen()),
        ),
      );
    }

    Future<void> scrollCentered(
      WidgetTester tester,
      Finder finder, {
      double delta = 200,
    }) async {
      await tester.scrollUntilVisible(finder, delta);
      await Scrollable.ensureVisible(
        tester.element(finder),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('renders French wallet hero, check-in streak, catalog, IAP card, and fits 320px width without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      expect(find.text('Portefeuille AKWABA'), findsOneWidget);
      expect(find.text('350 Cauris disponibles'), findsOneWidget);
      expect(
        find.text(
          'Compte Gratuit — Les discussions après match sont déjà illimitées.',
        ),
        findsOneWidget,
      );
      expect(find.text('Jour 1'), findsOneWidget);
      expect(find.text('Jour 6+'), findsOneWidget);
      await scrollCentered(tester, find.text('Le plus choisi en CI'));
      expect(find.text('Le plus choisi en CI'), findsOneWidget);
      expect(find.text('Pass Babi Gold • 1 Mois'), findsOneWidget);

      await scrollCentered(
        tester,
        find.byKey(const Key('iap_readiness_card')),
      );
      expect(
        find.text(
          'Apple App Store / Google Play — prêt pour synchronisation reçus',
        ),
        findsOneWidget,
      );
      await scrollCentered(
        tester,
        find.byKey(const Key('iap_restore_button')),
      );
      await tester.tap(find.byKey(const Key('iap_restore_button')));
      await tester.pumpAndSettle();
      verify(
        () => billingPort.restorePurchases(applicationUserName: 'usr_kouame'),
      ).called(1);

      await scrollCentered(
        tester,
        find.byKey(const Key('history_tab_orders')),
      );
      expect(find.text('+350 Cauris'), findsOneWidget);
      await tester.tap(find.byKey(const Key('history_tab_orders')));
      await tester.pumpAndSettle();
      expect(find.text('Historique des commandes GeniusPay'), findsOneWidget);
      expect(
        find.text('MTX-998877 • Pass Babi Gold • 1 Mois'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('displays active subscription tier and formatted expiry date', (tester) async {
      when(() => walletRepo.getWallet()).thenAnswer(
        (_) async => buildSampleWallet(
          caurisBalance: 850,
          subscriptionTier: 'babi_gold',
          subscriptionExpiresAt: '2026-12-28T12:00:00.000Z',
        ),
      );

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      expect(find.text('850 Cauris disponibles'), findsOneWidget);
      expect(
        find.textContaining('Pass actif : BABI_GOLD (Expire le 28/12/2026)'),
        findsOneWidget,
      );
    });

    testWidgets('handles daily check-in 200 and E8 400 alreadyClaimed smoothly', (tester) async {
      when(() => walletRepo.claimDailyCheckin()).thenAnswer(
        (_) async => const DailyCheckinResult(
          ok: true,
          alreadyClaimed: false,
          reward: 15,
          streak: 1,
          balance: 365,
          message: '+15 Cauris offerts (Série : 1 jour) !',
        ),
      );

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      when(() => walletRepo.getWallet()).thenAnswer(
        (_) async => buildSampleWallet(
          caurisBalance: 365,
          checkinStreak: 1,
          lastCheckinDate: '2026-11-28',
        ),
      );

      await scrollCentered(
        tester,
        find.byKey(const Key('daily_checkin_button')),
      );
      await tester.tap(find.byKey(const Key('daily_checkin_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('daily_checkin_notice')),
        findsOneWidget,
      );
      await scrollCentered(
        tester,
        find.byKey(const Key('wallet_hero_card')),
        delta: -200,
      );
      expect(find.text('365 Cauris disponibles'), findsOneWidget);

      // Next tap simulates E8 already claimed
      when(() => walletRepo.claimDailyCheckin()).thenAnswer(
        (_) async => const DailyCheckinResult(
          ok: false,
          alreadyClaimed: true,
          reward: 0,
          streak: 1,
          balance: 365,
          message: 'Bonus du jour déjà réclamé ! Reviens demain.',
        ),
      );

      await scrollCentered(
        tester,
        find.byKey(const Key('daily_checkin_button')),
      );
      await tester.tap(find.byKey(const Key('daily_checkin_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Bonus du jour déjà réclamé ! Reviens demain.'),
        findsWidgets,
      );
    });

    testWidgets('checkout sheet updates fee preview, hides sandbox buttons when paymentSandboxUi is false, and verifies status', (tester) async {
      when(
        () => walletRepo.initiateCheckout(
          itemCode: 'babi_gold',
          paymentMethod: 'orange_money',
          customerPhone: '+2250708112233',
          itemTitle: 'Pass Babi Gold • 1 Mois',
        ),
      ).thenAnswer(
        (_) async => CheckoutSession.fromCheckoutResponse(
          checkoutResponseJson(reference: 'MTX-LIVE-1', simulated: false),
          paymentMethod: 'orange_money',
        ),
      );
      when(() => walletRepo.checkPaymentStatus('MTX-LIVE-1')).thenAnswer(
        (_) async => PaymentStatusResult.fromJson(
          paymentStatusJson(
            reference: 'MTX-LIVE-1',
            status: 'completed',
            fulfilled: 1,
          ),
        ),
      );

      await tester.pumpWidget(buildTestApp(publicConfig: demoEnabledConfig));
      await tester.pumpAndSettle();

      await scrollCentered(
        tester,
        find.byKey(const Key('buy_plan_babi_gold')),
      );
      await tester.tap(find.byKey(const Key('buy_plan_babi_gold')));
      await tester.pumpAndSettle();

      // Default Wave fee estimate: ~188 FCFA
      expect(find.textContaining('~188 FCFA'), findsOneWidget);

      // Select Orange Money -> ~258 FCFA
      await tester.ensureVisible(
        find.byKey(const Key('payment_method_orange_money')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('payment_method_orange_money')));
      await tester.pumpAndSettle();
      expect(find.textContaining('~258 FCFA'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('launch_geniuspay_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('launch_geniuspay_button')));
      await tester.pumpAndSettle();

      // Step 2: Live Sandbox WebView & no local Sandbox simulator buttons
      expect(find.byKey(const Key('fake_geniuspay_webview')), findsOneWidget);
      expect(
        find.byKey(const Key('sandbox_complete_success_button')),
        findsNothing,
      );

      await tester.ensureVisible(
        find.byKey(const Key('checkout_open_external_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('checkout_open_external_button')));
      await tester.pump();
      expect(externalBrowserOpened, isTrue);

      await tester.ensureVisible(
        find.byKey(const Key('checkout_verify_status_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('checkout_verify_status_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Paiement GeniusPay validé !'), findsOneWidget);
    });

    testWidgets('shows local Sandbox webhook buttons ONLY when paymentSandboxUi && simulated', (tester) async {
      when(
        () => walletRepo.initiateCheckout(
          itemCode: 'babi_gold',
          paymentMethod: 'wave',
          customerPhone: '+2250708112233',
          itemTitle: 'Pass Babi Gold • 1 Mois',
        ),
      ).thenAnswer(
        (_) async => CheckoutSession.fromCheckoutResponse(
          checkoutResponseJson(
            reference: 'MTX-SIM-1',
            simulated: true,
            checkoutUrl: null,
          ),
          paymentMethod: 'wave',
        ),
      );
      when(
        () => walletRepo.completeSandbox(
          reference: 'MTX-SIM-1',
          paymentMethod: 'wave',
          outcome: 'success',
        ),
      ).thenAnswer(
        (_) async => SandboxCompleteResult(
          webhookVerified: true,
          eventType: 'payment.success',
          grantedSummary: 'Pass Babi Gold • 1 Mois activé + 500 Cauris',
          order: PaymentOrder.fromJson(
            paymentStatusJson(reference: 'MTX-SIM-1')['order']!
                as Map<String, dynamic>,
          ),
          user: buildKouameUser(caurisBalance: 850),
        ),
      );

      await tester.pumpWidget(
        buildTestApp(publicConfig: sandboxUiEnabledConfig),
      );
      await tester.pumpAndSettle();

      await scrollCentered(
        tester,
        find.byKey(const Key('buy_plan_babi_gold')),
      );
      await tester.tap(find.byKey(const Key('buy_plan_babi_gold')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('launch_geniuspay_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('launch_geniuspay_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('sandbox_complete_success_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('sandbox_complete_fail_button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('sandbox_complete_success_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Paiement GeniusPay validé !'), findsOneWidget);
    });

    testWidgets('renders _WalletHeroCard at 320x800 with passportActive=true and long city without RenderFlex overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final passportUser = buildKouameUser(
        caurisBalance: 1200,
        passportActive: true,
        passportTargetCity: 'Paris • Île-de-France',
      );
      when(() => walletRepo.getWallet()).thenAnswer(
        (_) async => buildSampleWallet(
          caurisBalance: 1200,
          subscriptionTier: 'diaspora_vip',
          passportActive: true,
          passportTargetCity: 'Paris • Île-de-France',
        ),
      );

      await tester.pumpWidget(buildTestApp(user: passportUser));
      await tester.pumpAndSettle();

      expect(find.text('Portefeuille AKWABA'), findsOneWidget);
      expect(find.text('Passeport • Paris • Île-de-France'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('GeniusPayCheckoutSheet._completeSandbox recovers cleanly on non-ApiException and keeps sandbox buttons enabled', (tester) async {
      when(
        () => walletRepo.initiateCheckout(
          itemCode: 'babi_gold',
          paymentMethod: 'wave',
          customerPhone: '+2250708112233',
          itemTitle: 'Pass Babi Gold • 1 Mois',
        ),
      ).thenAnswer(
        (_) async => CheckoutSession.fromCheckoutResponse(
          checkoutResponseJson(
            reference: 'MTX-SIM-ERR',
            simulated: true,
            checkoutUrl: null,
          ),
          paymentMethod: 'wave',
        ),
      );
      when(
        () => walletRepo.completeSandbox(
          reference: 'MTX-SIM-ERR',
          paymentMethod: 'wave',
          outcome: 'success',
        ),
      ).thenThrow(StateError('Unexpected socket reset'));

      await tester.pumpWidget(
        buildTestApp(publicConfig: sandboxUiEnabledConfig),
      );
      await tester.pumpAndSettle();

      await scrollCentered(
        tester,
        find.byKey(const Key('buy_plan_babi_gold')),
      );
      await tester.tap(find.byKey(const Key('buy_plan_babi_gold')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('launch_geniuspay_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('launch_geniuspay_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('sandbox_complete_success_button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text(
          'Impossible de finaliser la simulation Sandbox pour le moment.',
        ),
        findsOneWidget,
      );

      final successBtn = tester.widget<FilledButton>(
        find.byKey(const Key('sandbox_complete_success_button')),
      );
      final failBtn = tester.widget<OutlinedButton>(
        find.byKey(const Key('sandbox_complete_fail_button')),
      );
      expect(successBtn.onPressed, isNotNull);
      expect(failBtn.onPressed, isNotNull);
    });

    testWidgets('shows only one SnackBar when WsPaymentCompleted resolves open checkout sheet, and notifies consecutive WS purchases with identical summaries', (tester) async {
      when(
        () => walletRepo.initiateCheckout(
          itemCode: 'babi_gold',
          paymentMethod: 'wave',
          customerPhone: '+2250708112233',
          itemTitle: 'Pass Babi Gold • 1 Mois',
        ),
      ).thenAnswer(
        (_) async => CheckoutSession.fromCheckoutResponse(
          checkoutResponseJson(reference: 'MTX-WS-SHEET', simulated: true),
          paymentMethod: 'wave',
        ),
      );

      await tester.pumpWidget(
        buildTestApp(publicConfig: sandboxUiEnabledConfig),
      );
      await tester.pumpAndSettle();

      await scrollCentered(
        tester,
        find.byKey(const Key('buy_plan_babi_gold')),
      );
      await tester.tap(find.byKey(const Key('buy_plan_babi_gold')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('launch_geniuspay_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('launch_geniuspay_button')));
      await tester.pumpAndSettle();

      // Emit WsPaymentCompleted while checkout sheet is open
      wsController.add(
        const WsPaymentCompleted(
          reference: 'MTX-WS-SHEET',
          grantedSummary: 'Pass Babi Gold activé',
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(
        find.text('Paiement GeniusPay validé ! Pass Babi Gold activé'),
        findsOneWidget,
      );

      // Advance past the 4s SnackBar duration + 500ms exit animation:
      // if a 2nd SnackBar had been queued, it would now be visible.
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(
        find.text('Paiement GeniusPay validé ! Pass Babi Gold activé'),
        findsNothing,
      );

      // Now test two consecutive WS-only purchases with identical summaries
      wsController.add(
        const WsPaymentCompleted(
          reference: 'MTX-WS-A',
          grantedSummary: '+250 Cauris ajoutés',
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(
        find.text('Paiement GeniusPay validé ! +250 Cauris ajoutés'),
        findsOneWidget,
      );

      // Dismiss first SnackBar then emit second distinct reference with identical summary
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(
        find.text('Paiement GeniusPay validé ! +250 Cauris ajoutés'),
        findsNothing,
      );

      wsController.add(
        const WsPaymentCompleted(
          reference: 'MTX-WS-B',
          grantedSummary: '+250 Cauris ajoutés',
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(
        find.text('Paiement GeniusPay validé ! +250 Cauris ajoutés'),
        findsOneWidget,
      );
    });
  });
}
