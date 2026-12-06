import 'dart:async';

import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/dates/dates.dart';
import 'package:akwaba_mobile/features/payments/data/payment_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../dates_fixtures.dart';

class _MockDatesRepo extends Mock implements DatesRepository {}

class _MockRealtimeSocket extends Mock implements RealtimeSocket {}

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initialState) : super(autoBootstrap: false);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;
}

void main() {
  group('DatesController', () {
    late _MockDatesRepo repo;
    late _MockRealtimeSocket socket;
    late StreamController<WsEvent> wsController;
    late ProviderContainer container;

    setUp(() {
      repo = _MockDatesRepo();
      socket = _MockRealtimeSocket();
      wsController = StreamController<WsEvent>.broadcast();

      when(() => socket.events).thenAnswer((_) => wsController.stream);
      when(() => repo.fetchSpots(commune: 'all')).thenAnswer(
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
      when(() => repo.fetchTonightProfiles()).thenAnswer(
        (_) async => <TonightMember>[
          TonightMember.fromJson(tonightProfileJson()),
        ],
      );

      container = ProviderContainer(
        overrides: [
          datesRepositoryProvider.overrideWithValue(repo),
          realtimeSocketProvider.overrideWithValue(socket),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(
              AuthState(
                status: AuthStatus.authenticated,
                user: buildKouameUser(),
                publicConfig: demoEnabledConfig,
              ),
            ),
          ),
          datesControllerProvider.overrideWith(
            () => DatesController(autoLoad: false),
          ),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await wsController.close();
    });

    test('loadAll, filterByCommune, updateTonightMood, and WsPaymentCompleted booking sync', () async {
      final controller = container.read(datesControllerProvider.notifier);
      await controller.loadAll();

      var state = container.read(datesControllerProvider);
      expect(state.spots, hasLength(2));
      expect(state.myBookings, hasLength(1));
      expect(state.myBookings.first.isConfirmed, isFalse);
      expect(state.tonightMembers, hasLength(1));

      // Filter by Cocody
      when(() => repo.fetchSpots(commune: 'Cocody')).thenAnswer(
        (_) async => SpotsCatalogResponse(
          spots: <SafeDateSpot>[SafeDateSpot.fromJson(rawCocodySpotJson())],
          myBookings: state.myBookings,
        ),
      );
      await controller.filterByCommune('Cocody');
      state = container.read(datesControllerProvider);
      expect(state.selectedCommune, 'Cocody');
      expect(state.spots, hasLength(1));
      expect(state.spots.first.id, 'spot_cocody_bistro');

      // Update tonight mood syncs AuthController
      final updatedKouame = buildKouameUser().copyWith(
        tonightAvailable: true,
        tonightMood: 'Sunset sur Rooftop Zone 4',
      );
      when(
        () => repo.updateTonightStatus(
          available: true,
          mood: 'Sunset sur Rooftop Zone 4',
        ),
      ).thenAnswer((_) async => updatedKouame);

      final moodOk = await controller.updateTonightMood(
        available: true,
        mood: 'Sunset sur Rooftop Zone 4',
      );
      expect(moodOk, isTrue);
      expect(
        container.read(authControllerProvider).user?.tonightMood,
        'Sunset sur Rooftop Zone 4',
      );

      // WsPaymentCompleted refreshes bookings from pending -> confirmed
      when(() => repo.fetchSpots(commune: 'Cocody')).thenAnswer(
        (_) async => SpotsCatalogResponse(
          spots: <SafeDateSpot>[SafeDateSpot.fromJson(rawCocodySpotJson())],
          myBookings: <DateBooking>[
            DateBooking.fromJson(rawBookingJson(status: 'confirmed')),
          ],
        ),
      );

      wsController.add(
        const WsPaymentCompleted(
          reference: 'MTX-BOOK-1',
          grantedSummary: 'Pass Safe Date confirmé',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      state = container.read(datesControllerProvider);
      expect(state.myBookings.first.isConfirmed, isTrue);
    });

    test('createBookingSession delegates to repository and returns CheckoutSession', () async {
      final spot = buildSampleSpot();
      when(
        () => repo.createBooking(
          spot: spot,
          bookingDate: 'Vendredi • 19h30',
          guestsCount: 2,
          paymentMethod: 'wave',
          customerPhone: '+2250708112233',
        ),
      ).thenAnswer(
        (_) async => CheckoutSession.fromBookingResponse(
          bookingCreateResponseJson(),
          paymentMethod: 'wave',
        ),
      );

      final session = await container
          .read(datesControllerProvider.notifier)
          .createBookingSession(
            spot: spot,
            bookingDate: 'Vendredi • 19h30',
            guestsCount: 2,
            paymentMethod: 'wave',
            customerPhone: '+2250708112233',
          );

      expect(session.reference, 'MTX-DATE-1');
      expect(session.amountXof, 16000);
    });
  });
}
