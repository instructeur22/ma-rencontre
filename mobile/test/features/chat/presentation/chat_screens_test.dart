import 'dart:async';

import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/theme/akwaba_theme.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/auth/data/auth_models.dart';
import 'package:akwaba_mobile/features/auth/data/auth_repository.dart';
import 'package:akwaba_mobile/features/chat/chat.dart';
import 'package:akwaba_mobile/features/dates/dates.dart';
import 'package:akwaba_mobile/features/payments/application/wallet_controller.dart';
import 'package:akwaba_mobile/features/payments/data/wallet_repository.dart';
import 'package:akwaba_mobile/features/safety/data/safety_models.dart';
import 'package:akwaba_mobile/features/safety/data/safety_repository.dart';
import 'package:akwaba_mobile/features/voice/application/voice_player_controller.dart';
import 'package:akwaba_mobile/features/voice/data/voice_models.dart';
import 'package:akwaba_mobile/features/voice/data/voice_recorder_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../../dates/dates_fixtures.dart';
import '../../payments/payment_fixtures.dart';
import '../chat_fixtures.dart';

class _MockChatRepo extends Mock implements ChatRepository {}

class _MockDatesRepo extends Mock implements DatesRepository {}

class _MockWalletRepo extends Mock implements WalletRepository {}

class _MockSafetyRepo extends Mock implements SafetyRepository {}

class _MockRealtimeSocket extends Mock implements RealtimeSocket {}

class _MockVoiceRecorder extends Mock implements VoiceRecorderService {}

class _MockAudioPlayerAdapter extends Mock implements AudioPlayerAdapter {}

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockApiClient extends Mock implements AkwabaApiClient {}

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initialState) : super(autoBootstrap: false);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;
}

Future<void> pumpFrames(WidgetTester tester, {int count = 5}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    registerFallbackValue(
      const RecordedClip(
        base64Data: 'AAAA',
        mimeType: 'audio/mp4',
        durationSec: 4,
      ),
    );
    registerFallbackValue(const Duration(seconds: 60));
  });

  group('Chat screens & DirectMessageDialog', () {
    late _MockChatRepo chatRepo;
    late _MockDatesRepo datesRepo;
    late _MockWalletRepo walletRepo;
    late _MockSafetyRepo safetyRepo;
    late _MockRealtimeSocket socket;
    late _MockVoiceRecorder recorder;
    late _MockAudioPlayerAdapter audioAdapter;
    late StreamController<WsEvent> wsController;
    late StreamController<Duration> positionController;
    late StreamController<Duration?> durationController;
    late StreamController<PlayerState> playerStateController;

    setUp(() {
      chatRepo = _MockChatRepo();
      datesRepo = _MockDatesRepo();
      walletRepo = _MockWalletRepo();
      safetyRepo = _MockSafetyRepo();
      socket = _MockRealtimeSocket();
      recorder = _MockVoiceRecorder();
      audioAdapter = _MockAudioPlayerAdapter();
      wsController = StreamController<WsEvent>.broadcast();
      positionController = StreamController<Duration>.broadcast();
      durationController = StreamController<Duration?>.broadcast();
      playerStateController = StreamController<PlayerState>.broadcast();

      when(() => socket.events).thenAnswer((_) => wsController.stream);
      when(() => socket.sendTyping(any(), any())).thenReturn(true);

      when(() => audioAdapter.positionStream)
          .thenAnswer((_) => positionController.stream);
      when(() => audioAdapter.durationStream)
          .thenAnswer((_) => durationController.stream);
      when(() => audioAdapter.playerStateStream)
          .thenAnswer((_) => playerStateController.stream);
      when(() => audioAdapter.setUrl(any()))
          .thenAnswer((_) async => const Duration(seconds: 4));
      when(() => audioAdapter.play()).thenAnswer((_) async {});
      when(() => audioAdapter.pause()).thenAnswer((_) async {});
      when(() => audioAdapter.stop()).thenAnswer((_) async {});
      when(() => audioAdapter.dispose()).thenAnswer((_) async {});

      when(() => recorder.cancel()).thenAnswer((_) async {});
      when(() => recorder.dispose()).thenAnswer((_) async {});

      when(() => walletRepo.getCatalog())
          .thenAnswer((_) async => buildSampleCatalog());
      when(() => datesRepo.fetchSpots(commune: any(named: 'commune')))
          .thenAnswer(
        (_) async => SpotsCatalogResponse(
          spots: <SafeDateSpot>[SafeDateSpot.fromJson(rawSpotJson())],
          myBookings: const <DateBooking>[],
        ),
      );
    });

    tearDown(() async {
      await wsController.close();
      await positionController.close();
      await durationController.close();
      await playerStateController.close();
    });

    Widget buildHarness({
      required Widget child,
      UserSelf? user,
    }) {
      final activeUser = user ?? buildKouameUser(caurisBalance: 350);
      return ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(chatRepo),
          datesRepositoryProvider.overrideWithValue(datesRepo),
          walletRepositoryProvider.overrideWithValue(walletRepo),
          safetyRepositoryProvider.overrideWithValue(safetyRepo),
          realtimeSocketProvider.overrideWithValue(socket),
          voiceRecorderServiceProvider.overrideWithValue(recorder),
          audioPlayerAdapterProvider.overrideWithValue(audioAdapter),
          authRepositoryProvider.overrideWithValue(_MockAuthRepo()),
          apiClientProvider.overrideWithValue(_MockApiClient()),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(
              AuthState(
                status: AuthStatus.authenticated,
                user: activeUser,
                publicConfig: demoEnabledConfig,
              ),
            ),
          ),
          walletControllerProvider.overrideWith(
            () => WalletController(autoLoad: false),
          ),
        ],
        child: MaterialApp(
          theme: AkwabaTheme.light(useGoogleFonts: false),
          home: child,
        ),
      );
    }

    testWidgets('ChatTabScreen renders empty state and triggers onGoDiscover', (tester) async {
      when(() => chatRepo.fetchMatches())
          .thenAnswer((_) async => const <MatchThread>[]);
      var wentDiscover = false;

      await tester.pumpWidget(
        buildHarness(
          child: Scaffold(
            body: ChatTabScreen(
              onGoDiscover: () => wentDiscover = true,
            ),
          ),
        ),
      );
      await pumpFrames(tester);

      expect(find.text('Aucun match pour l’instant.'), findsOneWidget);
      await tester.tap(find.text('Découvrir des profils'));
      await tester.pump();
      expect(wentDiscover, isTrue);
    });

    testWidgets('ChatTabScreen fits 320x800 without overflow and shows typing + unread badges', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      when(() => chatRepo.fetchMatches()).thenAnswer(
        (_) async => <MatchThread>[buildSampleMatchThread(unreadCount: 2)],
      );

      await tester.pumpWidget(
        buildHarness(
          child: const Scaffold(body: ChatTabScreen()),
        ),
      );
      await pumpFrames(tester);

      expect(find.text('Conversations'), findsOneWidget);
      expect(find.text('2 non lus'), findsOneWidget);
      expect(find.text('Aya, 26'), findsOneWidget);
      expect(find.text('94%'), findsOneWidget);
      expect(tester.takeException(), isNull);

      wsController.add(
        const WsTyping(matchId: 'match_kouame_aya', senderId: 'usr_aya'),
      );
      await pumpFrames(tester, count: 2);
      expect(find.text("Aya est en train d'écrire..."), findsOneWidget);

      // Advance past 2600ms auto-clear timer
      await tester.pump(const Duration(milliseconds: 2700));
      expect(find.text("Aya est en train d'écrire..."), findsNothing);
    });

    testWidgets('ChatConversationScreen renders scam banner, icebreakers, voice playback, gifts, date invite response, and safety at 320x800', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      when(() => chatRepo.fetchMatches()).thenAnswer(
        (_) async => <MatchThread>[buildSampleMatchThread()],
      );
      when(() => chatRepo.fetchMessages('match_kouame_aya')).thenAnswer(
        (_) async => ChatMessagesResponse(
          matchId: 'match_kouame_aya',
          messages: <ChatMessage>[
            ChatMessage.fromJson(
              rawSqlMessageJson(
                id: 'msg_scam_1',
                senderId: 'usr_aya',
                content: 'Contacte moi sur wa.me/2250708',
                scamFlagged: 1,
                scamReason: 'Partage de lien externe détecté.',
              ),
            ),
            ChatMessage.fromJson(rawVoiceMessageJson(id: 'msg_voice_1')),
            ChatMessage.fromJson(rawGiftMessageJson(id: 'msg_gift_1')),
            ChatMessage.fromJson(
              rawDateInviteMessageJson(
                id: 'msg_inv_received',
                senderId: 'usr_aya',
                status: 'pending',
              ),
            ),
            // Outgoing pending invite must NOT show Accept/Decline buttons
            ChatMessage.fromJson(
              rawDateInviteMessageJson(
                id: 'msg_inv_mine',
                senderId: 'usr_kouame',
                status: 'pending',
              ),
            ),
          ],
        ),
      );

      var insufficientTriggered = false;

      await tester.pumpWidget(
        buildHarness(
          child: ChatConversationScreen(
            matchId: 'match_kouame_aya',
            initialPartner: buildSampleMatchThread().partner,
            onInsufficientCauris: () => insufficientTriggered = true,
          ),
        ),
      );
      await pumpFrames(tester, count: 6);

      // 1. Anti-Scam Banner & per-bubble note
      expect(find.byKey(const Key('chat_scam_banner')), findsOneWidget);
      expect(
        find.textContaining("N'envoyez jamais d'argent"),
        findsOneWidget,
      );
      expect(find.byKey(const Key('msg_scam_note_msg_scam_1')), findsOneWidget);

      // 2. Voice playback uses bounded frames (no pumpAndSettle hang)
      await tester.tap(find.byKey(const Key('voice_play_button_msg_voice_1')));
      await pumpFrames(tester, count: 3);
      verify(
        () => audioAdapter.setUrl(
          'https://akwaba-api-oc6l.onrender.com/assets/audio/aya-voice.wav',
        ),
      ).called(1);
      await tester.tap(find.byKey(const Key('voice_play_button_msg_voice_1')));
      await pumpFrames(tester, count: 2);

      // 3. Icebreaker chip fills input & sends message
      when(
        () => chatRepo.sendTextMessage(
          'match_kouame_aya',
          'Tu es plutôt attiéké poisson braisé à Marcory ou brunch posé à Cocody ?',
        ),
      ).thenAnswer(
        (_) async => SendMessageResponse(
          message: ChatMessage.fromJson(
            rawSqlMessageJson(
              id: 'msg_sent_1',
              senderId: 'usr_kouame',
              content:
                  'Tu es plutôt attiéké poisson braisé à Marcory ou brunch posé à Cocody ?',
            ),
          ),
          scamFlagged: false,
          scamSeverity: 'none',
          scamReason: '',
        ),
      );

      await tester.tap(find.byKey(const Key('icebreaker_chip_Brise-glace Babi')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat_send_button')));
      await pumpFrames(tester, count: 3);
      verify(
        () => chatRepo.sendTextMessage(
          'match_kouame_aya',
          'Tu es plutôt attiéké poisson braisé à Marcory ou brunch posé à Cocody ?',
        ),
      ).called(1);

      // 4. Voice record button -> start & stop uploads clip
      when(
        () => recorder.start(
          maxDuration: any(named: 'maxDuration'),
          onAutoStop: any(named: 'onAutoStop'),
        ),
      ).thenAnswer((_) async {});
      when(() => recorder.stop()).thenAnswer(
        (_) async => const RecordedClip(
          base64Data: 'QUJD',
          mimeType: 'audio/mp4',
          durationSec: 5,
        ),
      );
      when(() => chatRepo.sendVoiceMessage('match_kouame_aya', any()))
          .thenAnswer(
        (_) async => ChatMessage.fromJson(
          rawVoiceMessageJson(
            id: 'msg_voice_sent',
            senderId: 'usr_kouame',
            durationSec: 5,
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('chat_voice_record_button')));
      await pumpFrames(tester, count: 2);
      expect(find.text('Stop'), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat_voice_record_button')));
      await pumpFrames(tester, count: 4);
      verify(() => chatRepo.sendVoiceMessage('match_kouame_aya', any())).called(1);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();

      // 5. Date invite Accept/Decline shown ONLY for !isMe && pending
      expect(
        find.byKey(const Key('date_invite_accept_msg_inv_received')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('date_invite_accept_msg_inv_mine')),
        findsNothing,
      );

      when(
        () => chatRepo.respondDateInvite(
          matchId: 'match_kouame_aya',
          messageId: 'msg_inv_received',
          decision: 'accepted',
        ),
      ).thenAnswer(
        (_) async => RespondDateResult(
          inviteMessage: ChatMessage.fromJson(
            rawDateInviteMessageJson(
              id: 'msg_inv_received',
              senderId: 'usr_aya',
              status: 'accepted',
            ),
          ),
          replyMessage: ChatMessage.fromJson(
            rawSqlMessageJson(
              id: 'msg_inv_reply',
              senderId: 'usr_kouame',
              content: 'Safe Date accepté !',
            ),
          ),
        ),
      );

      await tester.ensureVisible(
        find.byKey(const Key('date_invite_accept_msg_inv_received')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('date_invite_accept_msg_inv_received')),
      );
      await pumpFrames(tester, count: 4);
      final ScrollableState scrollable =
          tester.state<ScrollableState>(find.byType(Scrollable).first);
      scrollable.position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('Accepté ✓'), findsOneWidget);

      // 5. Cultural gifts drawer -> 402 triggers onInsufficientCauris
      when(
        () => chatRepo.sendGift(
          matchId: 'match_kouame_aya',
          giftCode: 'escapade_assinie',
        ),
      ).thenThrow(
        const ApiException(
          statusCode: 402,
          code: 'INSUFFICIENT_CAURIS',
          message: '400 Cauris requis pour offrir Couronne Sunset Assinie.',
        ),
      );

      await tester.ensureVisible(
        find.byKey(const Key('chat_gift_drawer_button')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat_gift_drawer_button')));
      await pumpFrames(tester, count: 3);
      expect(find.byKey(const Key('cultural_gifts_drawer')), findsOneWidget);
      final giftScrollable = find.descendant(
        of: find.byKey(const Key('cultural_gifts_drawer')),
        matching: find.byType(Scrollable),
      );
      tester.state<ScrollableState>(giftScrollable).position.jumpTo(400);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('gift_item_escapade_assinie')));
      await pumpFrames(tester, count: 3);
      expect(insufficientTriggered, isTrue);
      // Le drawer reste ouvert après l'erreur 402 : on le referme pour la suite.
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('cultural_gifts_drawer')),
          matching: find.byType(IconButton),
        ),
      );
      await pumpFrames(tester, count: 2);

      // 7. Safety Signaler / Bloquer opens sheet
      when(
        () => safetyRepo.reportUser(
          targetId: 'usr_aya',
          reason: any(named: 'reason'),
          alsoBlock: true,
        ),
      ).thenAnswer(
        (_) async => const ReportResult(
          reported: true,
          blocked: true,
          targetTrustScore: 83,
        ),
      );
      await tester.tap(find.byKey(const Key('chat_report_block_button')));
      await pumpFrames(tester, count: 4);
      expect(find.text('Sécurité Bouclier Babi • Aya'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('DirectMessageDialog handles 400 BOUCLIER_BABI_BLOCKED, 402 INSUFFICIENT_CAURIS, and VIP free send', (tester) async {
      when(() => chatRepo.fetchMatches())
          .thenAnswer((_) async => const <MatchThread>[]);
      when(
        () => chatRepo.sendDirectDm(
          targetId: 'usr_maimouna',
          content: 'Envoie sur mon Wave',
        ),
      ).thenThrow(
        const ApiException(
          statusCode: 400,
          code: 'BOUCLIER_BABI_BLOCKED',
          message: 'Bouclier Babi : Demande d’envoi Mobile Money détectée.',
        ),
      );

      var rechargeTapped = false;

      await tester.pumpWidget(
        buildHarness(
          child: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDirectMessageDialog(
                    context,
                    target: const DirectDmTarget(
                      id: 'usr_maimouna',
                      name: 'Maïmouna',
                      commune: 'Marcory • Zone 4',
                    ),
                    onInsufficientCauris: () => rechargeTapped = true,
                  );
                },
                child: const Text('Open DM'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open DM'));
      await pumpFrames(tester, count: 4);

      expect(find.text('Envoyer un DM Direct avant match'), findsOneWidget);
      expect(find.text('Envoyer le DM (100 Cauris)'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('dm_direct_text_field')),
        'Envoie sur mon Wave',
      );
      await tester.tap(find.byKey(const Key('dm_direct_submit_button')));
      await pumpFrames(tester, count: 3);

      // Modal stays open and displays Bouclier Babi alert
      expect(find.byKey(const Key('dm_direct_bouclier_alert')), findsOneWidget);
      expect(find.text('Envoyer un DM Direct avant match'), findsOneWidget);

      // Now test 402 INSUFFICIENT_CAURIS -> Recharger des Cauris
      when(
        () => chatRepo.sendDirectDm(
          targetId: 'usr_maimouna',
          content: 'Salut Maïmouna !',
        ),
      ).thenThrow(
        const ApiException(
          statusCode: 402,
          code: 'INSUFFICIENT_CAURIS',
          message: '100 Cauris requis.',
        ),
      );

      await tester.enterText(
        find.byKey(const Key('dm_direct_text_field')),
        'Salut Maïmouna !',
      );
      await tester.tap(find.byKey(const Key('dm_direct_submit_button')));
      await pumpFrames(tester, count: 3);

      expect(find.byKey(const Key('dm_direct_recharge_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('dm_direct_recharge_button')));
      await pumpFrames(tester, count: 3);
      expect(rechargeTapped, isTrue);
    });

    testWidgets('DirectMessageDialog displays VIP free label for diaspora_vip', (tester) async {
      when(() => chatRepo.fetchMatches())
          .thenAnswer((_) async => const <MatchThread>[]);

      final vipUser = buildKouameUser(caurisBalance: 0)
          .copyWith(subscriptionTier: 'diaspora_vip');

      await tester.pumpWidget(
        buildHarness(
          user: vipUser,
          child: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDirectMessageDialog(
                    context,
                    target: const DirectDmTarget(
                      id: 'usr_maimouna',
                      name: 'Maïmouna',
                      commune: 'Cocody',
                    ),
                  );
                },
                child: const Text('Open VIP DM'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open VIP DM'));
      await pumpFrames(tester, count: 4);
      expect(find.text('Envoyer le DM (Gratuit VIP)'), findsOneWidget);
    });
  });
}
