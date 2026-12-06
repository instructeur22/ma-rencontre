import 'dart:async';

import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:akwaba_mobile/features/auth/application/auth_controller.dart';
import 'package:akwaba_mobile/features/chat/chat.dart';
import 'package:akwaba_mobile/features/voice/data/voice_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../auth/test_fixtures.dart';
import '../chat_fixtures.dart';

class _MockChatRepo extends Mock implements ChatRepository {}

class _MockRealtimeSocket extends Mock implements RealtimeSocket {}

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initialState) : super(autoBootstrap: false);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const RecordedClip(
        base64Data: 'AAAA',
        mimeType: 'audio/mp4',
        durationSec: 3,
      ),
    );
  });

  group('ChatThreadsController & ChatRoomController', () {
    late _MockChatRepo repo;
    late _MockRealtimeSocket socket;
    late StreamController<WsEvent> wsController;
    late ProviderContainer container;

    setUp(() {
      repo = _MockChatRepo();
      socket = _MockRealtimeSocket();
      wsController = StreamController<WsEvent>.broadcast();

      when(() => socket.events).thenAnswer((_) => wsController.stream);
      when(() => socket.sendTyping(any(), any())).thenReturn(true);
      when(() => repo.fetchMatches()).thenAnswer(
        (_) async => <MatchThread>[buildSampleMatchThread(unreadCount: 1)],
      );
      when(() => repo.fetchMessages('match_kouame_aya')).thenAnswer(
        (_) async => ChatMessagesResponse(
          matchId: 'match_kouame_aya',
          messages: <ChatMessage>[
            ChatMessage.fromJson(rawSqlMessageJson(id: 'msg_1')),
          ],
        ),
      );

      container = ProviderContainer(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repo),
          realtimeSocketProvider.overrideWithValue(socket),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(
              AuthState(
                status: AuthStatus.authenticated,
                user: buildKouameUser(caurisBalance: 350),
                publicConfig: demoEnabledConfig,
              ),
            ),
          ),
          chatThreadsControllerProvider.overrideWith(
            () => ChatThreadsController(autoLoad: false),
          ),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await wsController.close();
    });

    test('loads threads, updates unreadCount & lastMessage on WsMessage, and deduplicates', () async {
      await container.read(chatThreadsControllerProvider.notifier).loadThreads();
      var state = container.read(chatThreadsControllerProvider);
      expect(state.threads, hasLength(1));
      expect(state.unreadTotal, 1);

      final incomingJson = rawSqlMessageJson(
        id: 'msg_ws_1',
        senderId: 'usr_aya',
        content: 'On se capte ce soir ?',
      );
      wsController.add(
        WsMessage(matchId: 'match_kouame_aya', message: incomingJson),
      );
      await Future<void>.delayed(Duration.zero);

      state = container.read(chatThreadsControllerProvider);
      expect(state.unreadTotal, 2);
      expect(state.threads.first.lastMessage?.id, 'msg_ws_1');

      // Duplicate WS message with same ID must not increment unread twice
      wsController.add(
        WsMessage(matchId: 'match_kouame_aya', message: incomingJson),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(chatThreadsControllerProvider).unreadTotal, 2);
    });

    test('sendDirectDm updates AuthController caurisBalance and refreshes threads', () async {
      when(
        () => repo.sendDirectDm(
          targetId: 'usr_maimouna',
          content: 'Salut Maïmouna !',
        ),
      ).thenAnswer(
        (_) async => DirectDmResult(
          matchId: 'match_kouame_maimouna',
          message: ChatMessage.fromJson(
            rawSqlMessageJson(
              id: 'msg_dm_1',
              matchId: 'match_kouame_maimouna',
              senderId: 'usr_kouame',
              recipientId: 'usr_maimouna',
              content: 'Salut Maïmouna !',
            ),
          ),
          caurisBalance: 250,
        ),
      );

      final res = await container
          .read(chatThreadsControllerProvider.notifier)
          .sendDirectDm(
            targetId: 'usr_maimouna',
            content: 'Salut Maïmouna !',
          );
      expect(res.matchId, 'match_kouame_maimouna');
      expect(container.read(authControllerProvider).user?.caurisBalance, 250);
    });

    test('ChatRoomController handles typing throttle, WS deduplication, gifts, and date invite response', () async {
      await container.read(chatThreadsControllerProvider.notifier).loadThreads();
      final roomProvider = chatRoomControllerProvider('match_kouame_aya');
      final sub = container.listen(roomProvider, (_, _) {});
      addTearDown(sub.close);

      await Future<void>.delayed(Duration.zero);
      var room = container.read(roomProvider);
      expect(room.messages, hasLength(1));
      expect(room.partner?.id, 'usr_aya');

      // Outgoing typing
      container.read(roomProvider.notifier).onComposerChanged('Bonjour');
      verify(() => socket.sendTyping('match_kouame_aya', 'usr_aya')).called(1);

      // Incoming WsTyping activates indicator, then WsMessage clears it & deduplicates
      wsController.add(
        const WsTyping(matchId: 'match_kouame_aya', senderId: 'usr_aya'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(roomProvider).isPartnerTyping, isTrue);

      final wsMsg = rawSqlMessageJson(
        id: 'msg_ws_room',
        senderId: 'usr_aya',
        content: 'Coucou !',
      );
      wsController.add(WsMessage(matchId: 'match_kouame_aya', message: wsMsg));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(roomProvider).isPartnerTyping, isFalse);
      expect(container.read(roomProvider).messages, hasLength(2));

      // Duplicate WS message does not duplicate entry
      wsController.add(WsMessage(matchId: 'match_kouame_aya', message: wsMsg));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(roomProvider).messages, hasLength(2));

      // Gift updates balance
      when(
        () => repo.sendGift(
          matchId: 'match_kouame_aya',
          giftCode: 'rose_abidjan',
        ),
      ).thenAnswer(
        (_) async => SendGiftResult(
          message: ChatMessage.fromJson(rawGiftMessageJson()),
          caurisBalance: 300,
        ),
      );
      await container.read(roomProvider.notifier).sendGift('rose_abidjan');
      expect(container.read(authControllerProvider).user?.caurisBalance, 300);
      expect(container.read(roomProvider).messages.last.type, ChatMessageType.gift);

      // Date invite response updates invite in-place and appends reply
      wsController.add(
        WsMessage(
          matchId: 'match_kouame_aya',
          message: rawDateInviteMessageJson(id: 'msg_inv_1', status: 'pending'),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      when(
        () => repo.respondDateInvite(
          matchId: 'match_kouame_aya',
          messageId: 'msg_inv_1',
          decision: 'accepted',
        ),
      ).thenAnswer(
        (_) async => RespondDateResult(
          inviteMessage: ChatMessage.fromJson(
            rawDateInviteMessageJson(id: 'msg_inv_1', status: 'accepted'),
          ),
          replyMessage: ChatMessage.fromJson(
            rawSqlMessageJson(
              id: 'msg_reply_acc',
              senderId: 'usr_kouame',
              content: 'Safe Date accepté !',
            ),
          ),
        ),
      );

      await container.read(roomProvider.notifier).respondDateInvite(
            messageId: 'msg_inv_1',
            decision: 'accepted',
          );
      room = container.read(roomProvider);
      final updatedInvite =
          room.messages.firstWhere((m) => m.id == 'msg_inv_1');
      expect(updatedInvite.dateInviteMeta?.isAccepted, isTrue);
      expect(room.messages.last.id, 'msg_reply_acc');
    });
  });
}
