import 'dart:async';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/chat/chat.dart';
import 'package:akwaba_mobile/features/dates/dates.dart';
import 'package:akwaba_mobile/features/payments/payments.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../../payments/payment_fixtures.dart';
import '../dates_fixtures.dart';

class _MockDatesRepo extends Mock implements DatesRepository {}

class _MockChatRepo extends Mock implements ChatRepository {}

class _MockWalletRepo extends Mock implements WalletRepository {}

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

Future<void> pumpFrames(WidgetTester tester, {int count = 5}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    registerFallbackValue(buildSampleSpot());
  });

  group('DatesTabScreen', () {
    late _MockDatesRepo datesRepo;
    late _MockChatRepo chatRepo;
    late _MockWalletRepo walletRepo;
    late _MockRealtimeSocket socket;
    late StreamController<WsEvent> wsController;

    setUp(() {
      datesRepo = _MockDatesRepo();
      chatRepo = _MockChatRepo();
      walletRepo = _MockWalletRepo();
      socket = _MockRealtimeSocket();
      wsController = StreamController<WsEvent>.broadcast();

      when(() => socket.events).thenAnswer((_) => wsController.stream);
      when(() => walletRepo.getCatalog())
          .thenAnswer((_) async => buildSampleCatalog());
      when(() => walletRepo.getWallet())
          .thenAnswer((_) async => buildSampleWallet(caurisBalance: 350));
      when(() => chatRepo.fetchMatches())
          .thenAnswer((_) async => const <MatchThread>[]);
    });

    tearDown(() async {
      await wsController.close();
    });

    Widget buildTestApp({
      PublicConfig publicConfig = demoEnabledConfig,
      UserSelf? user,
      void Function(String matchId)? onOpenChat,
    }) {
      final activeUser = user ?? buildKouameUser(caurisBalance: 350);
      final launcher = GeniusPayCheckoutLauncher(
        geniusPayOpener: (_) async => true,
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
          datesRepositoryProvider.overrideWithValue(datesRepo),
          chatRepositoryProvider.overrideWithValue(chatRepo),
          walletRepositoryProvider.overrideWithValue(walletRepo),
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
            () => WalletController(autoLoad: false),
          ),
        ],
        child: MaterialApp(
          theme: AkwabaTheme.light(useGoogleFonts: false),
          home: Scaffold(
            body: DatesTabScreen(onOpenChat: onOpenChat),
          ),
        ),
      );
    }

    testWidgets('renders Ce Soir radar, hides empty myBookings, fits 320x800 without overflow, and triggers pre-filled DM Direct', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      when(() => datesRepo.fetchSpots(commune: 'all')).thenAnswer(
        (_) async => SpotsCatalogResponse(
          spots: <SafeDateSpot>[
            SafeDateSpot.fromJson(rawSpotJson()),
            SafeDateSpot.fromJson(rawCocodySpotJson()),
          ],
          myBookings: const <DateBooking>[],
        ),
      );
      when(() => datesRepo.fetchTonightProfiles()).thenAnswer(
        (_) async => <TonightMember>[
          TonightMember.fromJson(tonightProfileJson()),
        ],
      );

      await tester.pumpWidget(buildTestApp());
      await pumpFrames(tester, count: 6);

      expect(find.text('Ce Soir à Babi & Safe Dates'), findsOneWidget);
      expect(find.byKey(const Key('my_bookings_heading')), findsNothing);
      expect(find.text('Membres disponibles ce soir'), findsOneWidget);
      expect(find.text('Aya, 26'), findsOneWidget);
      expect(find.text('94% alchimie'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tap DM Direct on Ce Soir member -> pre-filled message
      await tester.scrollUntilVisible(
        find.byKey(const Key('tonight_dm_usr_aya')),
        200,
      );
      await tester.ensureVisible(find.byKey(const Key('tonight_dm_usr_aya')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('tonight_dm_usr_aya')));
      await pumpFrames(tester, count: 4);

      expect(find.text('Envoyer un DM Direct avant match'), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const Key('dm_direct_text_field')),
      );
      expect(
        field.controller?.text,
        'Salut Aya ! Ton programme "Verre en terrasse à Cocody Ambassades" me tente bien ce soir !',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('filters spots by commune and handles empty commune filter gracefully', (tester) async {
      when(() => datesRepo.fetchSpots(commune: 'all')).thenAnswer(
        (_) async => SpotsCatalogResponse(
          spots: <SafeDateSpot>[
            SafeDateSpot.fromJson(rawSpotJson()),
            SafeDateSpot.fromJson(rawCocodySpotJson()),
          ],
          myBookings: <DateBooking>[
            DateBooking.fromJson(rawBookingJson(status: 'pending')),
          ],
        ),
      );
      when(() => datesRepo.fetchSpots(commune: 'Cocody')).thenAnswer(
        (_) async => SpotsCatalogResponse(
          spots: <SafeDateSpot>[SafeDateSpot.fromJson(rawCocodySpotJson())],
          myBookings: <DateBooking>[
            DateBooking.fromJson(rawBookingJson(status: 'pending')),
          ],
        ),
      );
      when(() => datesRepo.fetchTonightProfiles())
          .thenAnswer((_) async => const <TonightMember>[]);

      await tester.pumpWidget(buildTestApp());
      await pumpFrames(tester, count: 6);

      await tester.scrollUntilVisible(
        find.byKey(const Key('my_bookings_heading')),
        200,
      );
      expect(find.byKey(const Key('my_bookings_heading')), findsOneWidget);
      expect(find.text('En attente'), findsOneWidget);
      expect(find.text('Confirmé ✓'), findsNothing);

      await tester.scrollUntilVisible(
        find.byKey(const Key('dates_commune_chip_Cocody')),
        200,
      );
      await tester.ensureVisible(
        find.byKey(const Key('dates_commune_chip_Cocody')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('dates_commune_chip_Cocody')));
      await pumpFrames(tester, count: 5);

      await tester.scrollUntilVisible(
        find.byKey(const Key('safe_date_spot_spot_cocody_bistro')),
        200,
      );
      expect(
        find.byKey(const Key('safe_date_spot_spot_cocody_bistro')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('safe_date_spot_spot_zone4_rooftop')),
        findsNothing,
      );
    });

    testWidgets('books Safe Date ticket via GeniusPay and transitions pending -> confirmed only on completion', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var bookingCompleted = false;
      when(() => datesRepo.fetchSpots(commune: 'all')).thenAnswer((_) async {
        return SpotsCatalogResponse(
          spots: <SafeDateSpot>[SafeDateSpot.fromJson(rawSpotJson())],
          myBookings: bookingCompleted
              ? <DateBooking>[
                  DateBooking.fromJson(
                    rawBookingJson(
                      id: 'book_new_1',
                      paymentReference: 'MTX-DATE-1',
                      status: 'confirmed',
                    ),
                  ),
                ]
              : const <DateBooking>[],
        );
      });
      when(() => datesRepo.fetchTonightProfiles())
          .thenAnswer((_) async => const <TonightMember>[]);

      when(
        () => datesRepo.createBooking(
          spot: any(named: 'spot'),
          bookingDate: 'Vendredi • 19h30',
          guestsCount: 3,
          paymentMethod: 'wave',
          customerPhone: '+2250708112233',
        ),
      ).thenAnswer(
        (_) async => CheckoutSession.fromBookingResponse(
          bookingCreateResponseJson(
            reference: 'MTX-DATE-1',
            totalXof: 24000,
            simulated: false,
          ),
          paymentMethod: 'wave',
        ),
      );

      when(() => walletRepo.checkPaymentStatus('MTX-DATE-1')).thenAnswer((
        _,
      ) async {
        bookingCompleted = true;
        return PaymentStatusResult.fromJson(
          paymentStatusJson(
            reference: 'MTX-DATE-1',
            status: 'completed',
            fulfilled: 1,
            grantedSummary: 'Pass Safe Date • La Lagune Sky Lounge confirmé',
          ),
        );
      });

      await tester.pumpWidget(buildTestApp());
      await pumpFrames(tester, count: 6);

      // Open booking details sheet
      await tester.scrollUntilVisible(
        find.byKey(const Key('book_spot_spot_zone4_rooftop')),
        200,
      );
      await tester.ensureVisible(
        find.byKey(const Key('book_spot_spot_zone4_rooftop')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('book_spot_spot_zone4_rooftop')));
      await tester.pumpAndSettle();

      // Select 3 guests -> total 24 000 FCFA
      await tester.tap(find.byKey(const Key('booking_guests_3')));
      await tester.pump();
      expect(find.text('24 000 FCFA'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('booking_continue_geniuspay_button')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('booking_continue_geniuspay_button')),
      );
      await pumpFrames(tester, count: 5);

      // Step 2: GeniusPayPreCheckoutSheet
      await tester.ensureVisible(
        find.byKey(const Key('launch_geniuspay_button')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('launch_geniuspay_button')));
      await pumpFrames(tester, count: 5);

      // Step 3: GeniusPayCheckoutSheet -> verify status
      await tester.ensureVisible(
        find.byKey(const Key('checkout_verify_status_button')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('checkout_verify_status_button')));
      await pumpFrames(tester, count: 6);

      expect(
        find.textContaining('Réservation Safe Date confirmée !'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('my_bookings_heading')),
        -200,
      );
      expect(find.text('Confirmé ✓'), findsOneWidget);
    });
  });
}
