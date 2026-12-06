import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/ws/realtime_socket.dart';
import '../../auth/application/auth_controller.dart';
import '../../voice/data/voice_models.dart';
import '../data/chat_models.dart';
import '../data/chat_repository.dart';

class ChatThreadsState {
  const ChatThreadsState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.threads = const <MatchThread>[],
    this.activeMatchId,
    this.typingByMatchId = const <String, bool>{},
    this.errorMessage,
    this.wsBannerNotice,
  });

  final bool isLoading;
  final bool isRefreshing;
  final List<MatchThread> threads;
  final String? activeMatchId;
  final Map<String, bool> typingByMatchId;
  final String? errorMessage;
  final String? wsBannerNotice;

  int get unreadTotal =>
      threads.fold<int>(0, (sum, thread) => sum + thread.unreadCount);

  ChatThreadsState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    List<MatchThread>? threads,
    String? activeMatchId,
    bool clearActiveMatchId = false,
    Map<String, bool>? typingByMatchId,
    String? errorMessage,
    bool clearError = false,
    String? wsBannerNotice,
    bool clearWsBannerNotice = false,
  }) {
    return ChatThreadsState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      threads: threads ?? this.threads,
      activeMatchId:
          clearActiveMatchId ? null : (activeMatchId ?? this.activeMatchId),
      typingByMatchId: typingByMatchId ?? this.typingByMatchId,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      wsBannerNotice: clearWsBannerNotice
          ? null
          : (wsBannerNotice ?? this.wsBannerNotice),
    );
  }
}

class ChatThreadsController extends Notifier<ChatThreadsState> {
  ChatThreadsController({this.autoLoad = true});

  final bool autoLoad;
  StreamSubscription<WsEvent>? _wsSub;
  final Map<String, Timer> _typingTimers = <String, Timer>{};
  bool _initialLoadTriggered = false;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);
  RealtimeSocket get _socket => ref.read(realtimeSocketProvider);

  String? get _currentUserId => ref.read(authControllerProvider).user?.id;

  @override
  ChatThreadsState build() {
    _wsSub?.cancel();
    _wsSub = _socket.events.listen(_handleWsEvent);

    ref.onDispose(() {
      _wsSub?.cancel();
      _wsSub = null;
      for (final timer in _typingTimers.values) {
        timer.cancel();
      }
      _typingTimers.clear();
    });

    if (autoLoad && !_initialLoadTriggered) {
      _initialLoadTriggered = true;
      Future.microtask(loadThreads);
    }

    return ChatThreadsState(isLoading: autoLoad);
  }

  void _handleWsEvent(WsEvent event) {
    if (!ref.mounted) {
      return;
    }
    switch (event) {
      case WsMessage():
        _onWsMessage(event);
      case WsMatch():
        final partnerName = event.partner['name']?.toString().trim() ?? '';
        state = state.copyWith(
          wsBannerNotice: partnerName.isNotEmpty
              ? 'Nouveau match avec $partnerName !'
              : 'Nouveau match !',
        );
        unawaited(refreshSilently());
      case WsTyping():
        if (event.senderId != _currentUserId) {
          _activateTypingForMatch(event.matchId);
        }
      case WsPaymentCompleted():
        state = state.copyWith(
          wsBannerNotice:
              'Paiement GeniusPay confirmé : ${event.grantedSummary}',
        );
      case WsVerificationUpdated():
        final user = ref.read(authControllerProvider).user;
        if (user != null) {
          ref.read(authControllerProvider.notifier).updateUser(
                user.copyWith(
                  verified225: event.verified225,
                  trustScore: event.trustScore > 0
                      ? event.trustScore
                      : user.trustScore,
                ),
              );
        }
        final notice = event.verified225
            ? 'Bouclier Babi : badge Vérifié 225 activé ! Score : ${event.trustScore}/100'
            : 'Bouclier Babi : selfie refusé (${event.note ?? 'réessayez'}). Vous pouvez réessayer.';
        state = state.copyWith(wsBannerNotice: notice);
      case WsConnected():
      case WsPong():
      case WsAccountTerminated():
      case WsUnknown():
        break;
    }
  }

  void _onWsMessage(WsMessage event) {
    final msg = ChatMessage.fromJson(event.message);
    final idx = state.threads.indexWhere((t) => t.id == event.matchId);
    _clearTypingForMatch(event.matchId);

    if (idx == -1) {
      state = state.copyWith(
        wsBannerNotice: 'Nouveau message reçu dans votre Salon Privé',
      );
      unawaited(refreshSilently());
      return;
    }

    final existing = state.threads[idx];
    final isDuplicate = existing.lastMessage?.id == msg.id && msg.id.isNotEmpty;
    final isIncoming =
        msg.senderId.isNotEmpty && msg.senderId != _currentUserId;
    final isInActiveRoom = state.activeMatchId == event.matchId;

    final nextUnread = (isIncoming && !isInActiveRoom && !isDuplicate)
        ? existing.unreadCount + 1
        : existing.unreadCount;

    final updatedThread = existing.copyWith(
      lastMessage: msg,
      unreadCount: nextUnread,
    );

    final nextThreads = <MatchThread>[
      updatedThread,
      ...state.threads.where((t) => t.id != event.matchId),
    ];

    state = state.copyWith(
      threads: nextThreads,
      wsBannerNotice: (isIncoming && !isInActiveRoom && !isDuplicate)
          ? 'Nouveau message reçu dans votre Salon Privé'
          : state.wsBannerNotice,
    );
  }

  void _activateTypingForMatch(String matchId) {
    if (matchId.isEmpty) {
      return;
    }
    _typingTimers[matchId]?.cancel();
    final nextMap = Map<String, bool>.from(state.typingByMatchId);
    nextMap[matchId] = true;
    state = state.copyWith(typingByMatchId: nextMap);

    _typingTimers[matchId] = Timer(
      const Duration(milliseconds: 2600),
      () {
        _typingTimers.remove(matchId);
        if (!ref.mounted) {
          return;
        }
        _clearTypingForMatch(matchId);
      },
    );
  }

  void _clearTypingForMatch(String matchId) {
    _typingTimers[matchId]?.cancel();
    _typingTimers.remove(matchId);
    if (state.typingByMatchId[matchId] == true) {
      final nextMap = Map<String, bool>.from(state.typingByMatchId);
      nextMap[matchId] = false;
      state = state.copyWith(typingByMatchId: nextMap);
    }
  }

  Future<void> loadThreads() async {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final matches = await _repo.fetchMatches();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        threads: matches,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Impossible de charger votre Salon Privé.',
      );
    }
  }

  Future<void> refresh() async {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(isRefreshing: true, clearError: true);
    try {
      final matches = await _repo.fetchMatches();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isRefreshing: false,
        threads: matches,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(isRefreshing: false, errorMessage: e.message);
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isRefreshing: false,
        errorMessage: 'Échec de l’actualisation des conversations.',
      );
    }
  }

  Future<void> refreshSilently() async {
    if (!ref.mounted) {
      return;
    }
    try {
      final matches = await _repo.fetchMatches();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(threads: matches);
    } catch (_) {
      // Best-effort refresh.
    }
  }

  void setActiveMatch(String? matchId) {
    if (!ref.mounted) {
      return;
    }
    if (matchId == null) {
      state = state.copyWith(clearActiveMatchId: true);
      return;
    }
    state = state.copyWith(activeMatchId: matchId);
    markMatchReadLocally(matchId);
  }

  void markMatchReadLocally(String matchId) {
    if (!ref.mounted) {
      return;
    }
    final nextThreads = state.threads
        .map(
          (t) => t.id == matchId ? t.copyWith(unreadCount: 0) : t,
        )
        .toList(growable: false);
    state = state.copyWith(threads: nextThreads);
  }

  void updateThreadLastMessage(String matchId, ChatMessage message) {
    if (!ref.mounted) {
      return;
    }
    final idx = state.threads.indexWhere((t) => t.id == matchId);
    if (idx == -1) {
      return;
    }
    final updated = state.threads[idx].copyWith(
      lastMessage: message,
      unreadCount: 0,
    );
    final nextThreads = <MatchThread>[
      updated,
      ...state.threads.where((t) => t.id != matchId),
    ];
    state = state.copyWith(threads: nextThreads);
  }

  void removeBlockedMatch(String matchId) {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      threads: state.threads
          .where((t) => t.id != matchId)
          .toList(growable: false),
      clearActiveMatchId: state.activeMatchId == matchId,
    );
  }

  void clearWsBannerNotice() {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(clearWsBannerNotice: true);
  }

  Future<DirectDmResult> sendDirectDm({
    required String targetId,
    required String content,
  }) async {
    final result = await _repo.sendDirectDm(
      targetId: targetId,
      content: content,
    );
    if (!ref.mounted) {
      return result;
    }
    final currentUser = ref.read(authControllerProvider).user;
    if (currentUser != null && result.caurisBalance != null) {
      ref.read(authControllerProvider.notifier).updateUser(
            currentUser.copyWith(caurisBalance: result.caurisBalance),
          );
    }
    unawaited(refreshSilently());
    return result;
  }
}

final chatThreadsControllerProvider =
    NotifierProvider<ChatThreadsController, ChatThreadsState>(
  ChatThreadsController.new,
);

class ChatRoomState {
  const ChatRoomState({
    required this.matchId,
    this.partner,
    this.isLoading = false,
    this.isSendingText = false,
    this.isSendingVoice = false,
    this.isSendingGift = false,
    this.isSendingDateInvite = false,
    this.respondingMessageId,
    this.messages = const <ChatMessage>[],
    this.isPartnerTyping = false,
    this.errorMessage,
    this.scamAlertMessage,
    this.infoNotice,
  });

  final String matchId;
  final ChatPartner? partner;
  final bool isLoading;
  final bool isSendingText;
  final bool isSendingVoice;
  final bool isSendingGift;
  final bool isSendingDateInvite;
  final String? respondingMessageId;
  final List<ChatMessage> messages;
  final bool isPartnerTyping;
  final String? errorMessage;
  final String? scamAlertMessage;
  final String? infoNotice;

  bool get anyScamFlagged => messages.any((m) => m.scamFlagged);

  ChatRoomState copyWith({
    ChatPartner? partner,
    bool? isLoading,
    bool? isSendingText,
    bool? isSendingVoice,
    bool? isSendingGift,
    bool? isSendingDateInvite,
    String? respondingMessageId,
    bool clearRespondingMessageId = false,
    List<ChatMessage>? messages,
    bool? isPartnerTyping,
    String? errorMessage,
    bool clearError = false,
    String? scamAlertMessage,
    bool clearScamAlert = false,
    String? infoNotice,
    bool clearInfoNotice = false,
  }) {
    return ChatRoomState(
      matchId: matchId,
      partner: partner ?? this.partner,
      isLoading: isLoading ?? this.isLoading,
      isSendingText: isSendingText ?? this.isSendingText,
      isSendingVoice: isSendingVoice ?? this.isSendingVoice,
      isSendingGift: isSendingGift ?? this.isSendingGift,
      isSendingDateInvite: isSendingDateInvite ?? this.isSendingDateInvite,
      respondingMessageId: clearRespondingMessageId
          ? null
          : (respondingMessageId ?? this.respondingMessageId),
      messages: messages ?? this.messages,
      isPartnerTyping: isPartnerTyping ?? this.isPartnerTyping,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      scamAlertMessage:
          clearScamAlert ? null : (scamAlertMessage ?? this.scamAlertMessage),
      infoNotice: clearInfoNotice ? null : (infoNotice ?? this.infoNotice),
    );
  }
}

class ChatRoomController extends Notifier<ChatRoomState> {
  ChatRoomController(this.matchId) : autoLoad = true;

  ChatRoomController.manual(this.matchId) : autoLoad = false;

  final String matchId;
  final bool autoLoad;

  StreamSubscription<WsEvent>? _wsSub;
  Timer? _typingTimer;
  bool _initialLoadTriggered = false;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);
  RealtimeSocket get _socket => ref.read(realtimeSocketProvider);

  String? get _currentUserId => ref.read(authControllerProvider).user?.id;

  @override
  ChatRoomState build() {
    _wsSub?.cancel();
    _wsSub = _socket.events.listen(_handleWsEvent);

    ref.onDispose(() {
      _wsSub?.cancel();
      _wsSub = null;
      _typingTimer?.cancel();
      _typingTimer = null;
    });

    final threads = ref.read(chatThreadsControllerProvider).threads;
    ChatPartner? initialPartner;
    for (final t in threads) {
      if (t.id == matchId) {
        initialPartner = t.partner;
        break;
      }
    }

    if (autoLoad && !_initialLoadTriggered) {
      _initialLoadTriggered = true;
      Future.microtask(loadMessages);
    }

    return ChatRoomState(
      matchId: matchId,
      partner: initialPartner,
      isLoading: autoLoad,
    );
  }

  void setInitialPartner(ChatPartner? partner) {
    if (!ref.mounted || partner == null || state.partner != null) {
      return;
    }
    state = state.copyWith(partner: partner);
  }

  void _handleWsEvent(WsEvent event) {
    if (!ref.mounted) {
      return;
    }
    if (event is WsMessage && event.matchId == matchId) {
      final msg = ChatMessage.fromJson(event.message);
      _typingTimer?.cancel();
      _typingTimer = null;
      final hadPendingInvite = state.messages.any(
        (m) =>
            m.type == ChatMessageType.dateInvite &&
            m.dateInviteMeta?.isPending == true,
      );
      state = state.copyWith(
        messages: _upsertMessage(state.messages, msg),
        isPartnerTyping: false,
      );
      if (msg.type == ChatMessageType.text &&
          msg.senderId != _currentUserId &&
          hadPendingInvite) {
        unawaited(refreshMessagesSilently());
      }
    } else if (event is WsTyping &&
        event.matchId == matchId &&
        event.senderId != _currentUserId) {
      _typingTimer?.cancel();
      state = state.copyWith(isPartnerTyping: true);
      _typingTimer = Timer(
        const Duration(milliseconds: 2600),
        () {
          _typingTimer = null;
          if (!ref.mounted) {
            return;
          }
          state = state.copyWith(isPartnerTyping: false);
        },
      );
    }
  }

  Future<void> loadMessages({ChatPartner? fallbackPartner}) async {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      partner: state.partner ?? fallbackPartner,
    );
    try {
      final res = await _repo.fetchMessages(matchId);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        messages: res.messages,
        clearError: true,
      );
      ref
          .read(chatThreadsControllerProvider.notifier)
          .markMatchReadLocally(matchId);
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Impossible de charger les messages de cette discussion.',
      );
    }
  }

  Future<void> refreshMessagesSilently() async {
    if (!ref.mounted) {
      return;
    }
    try {
      final res = await _repo.fetchMessages(matchId);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(messages: res.messages);
    } catch (_) {
      // Best-effort sync.
    }
  }

  void onComposerChanged(String text) {
    final partnerId = state.partner?.id ?? '';
    if (text.trim().isEmpty || partnerId.isEmpty) {
      return;
    }
    _socket.sendTyping(matchId, partnerId);
  }

  Future<SendMessageResponse?> sendText(String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty || state.isSendingText) {
      return null;
    }
    state = state.copyWith(
      isSendingText: true,
      clearError: true,
      clearScamAlert: true,
      clearInfoNotice: true,
    );
    try {
      final res = await _repo.sendTextMessage(matchId, trimmed);
      if (!ref.mounted) {
        return res;
      }
      final scamNotice = res.scamFlagged && res.scamReason.isNotEmpty
          ? 'Bouclier Babi : ${res.scamReason}'
          : null;
      state = state.copyWith(
        isSendingText: false,
        messages: _upsertMessage(state.messages, res.message),
        scamAlertMessage: scamNotice,
      );
      ref
          .read(chatThreadsControllerProvider.notifier)
          .updateThreadLastMessage(matchId, res.message);
      return res;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSendingText: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSendingText: false,
        errorMessage: 'Impossible d’envoyer votre message.',
      );
      return null;
    }
  }

  Future<ChatMessage?> sendVoice(RecordedClip clip) async {
    if (state.isSendingVoice) {
      return null;
    }
    state = state.copyWith(
      isSendingVoice: true,
      clearError: true,
      clearInfoNotice: true,
    );
    try {
      final msg = await _repo.sendVoiceMessage(matchId, clip);
      if (!ref.mounted) {
        return msg;
      }
      state = state.copyWith(
        isSendingVoice: false,
        messages: _upsertMessage(state.messages, msg),
      );
      ref
          .read(chatThreadsControllerProvider.notifier)
          .updateThreadLastMessage(matchId, msg);
      return msg;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSendingVoice: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSendingVoice: false,
        errorMessage: 'Impossible d’envoyer la note vocale.',
      );
      return null;
    }
  }

  Future<SendGiftResult?> sendGift(String giftCode) async {
    if (state.isSendingGift) {
      return null;
    }
    state = state.copyWith(
      isSendingGift: true,
      clearError: true,
      clearInfoNotice: true,
    );
    try {
      final res = await _repo.sendGift(matchId: matchId, giftCode: giftCode);
      if (!ref.mounted) {
        return res;
      }
      final user = ref.read(authControllerProvider).user;
      if (user != null && res.caurisBalance != null) {
        ref.read(authControllerProvider.notifier).updateUser(
              user.copyWith(caurisBalance: res.caurisBalance),
            );
      }
      state = state.copyWith(
        isSendingGift: false,
        messages: _upsertMessage(state.messages, res.message),
        infoNotice: 'Cadeau culturel envoyé !',
      );
      ref
          .read(chatThreadsControllerProvider.notifier)
          .updateThreadLastMessage(matchId, res.message);
      return res;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSendingGift: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSendingGift: false,
        errorMessage: 'Impossible d’envoyer ce cadeau culturel.',
      );
      return null;
    }
  }

  Future<ChatMessage?> sendDateInvite({
    required String spotId,
    required String proposedDate,
    String note = '',
  }) async {
    if (state.isSendingDateInvite) {
      return null;
    }
    state = state.copyWith(
      isSendingDateInvite: true,
      clearError: true,
      clearInfoNotice: true,
    );
    try {
      final msg = await _repo.sendDateInvite(
        matchId: matchId,
        spotId: spotId,
        proposedDate: proposedDate,
        note: note,
      );
      if (!ref.mounted) {
        return msg;
      }
      state = state.copyWith(
        isSendingDateInvite: false,
        messages: _upsertMessage(state.messages, msg),
        infoNotice: 'Invitation Safe Date envoyée !',
      );
      ref
          .read(chatThreadsControllerProvider.notifier)
          .updateThreadLastMessage(matchId, msg);
      return msg;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSendingDateInvite: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSendingDateInvite: false,
        errorMessage: 'Impossible d’envoyer l’invitation Safe Date.',
      );
      return null;
    }
  }

  Future<RespondDateResult?> respondDateInvite({
    required String messageId,
    required String decision,
  }) async {
    if (state.respondingMessageId != null) {
      return null;
    }
    state = state.copyWith(
      respondingMessageId: messageId,
      clearError: true,
      clearInfoNotice: true,
    );
    try {
      final res = await _repo.respondDateInvite(
        matchId: matchId,
        messageId: messageId,
        decision: decision,
      );
      if (!ref.mounted) {
        return res;
      }
      var updated = _upsertMessage(state.messages, res.inviteMessage);
      updated = _upsertMessage(updated, res.replyMessage);
      state = state.copyWith(
        clearRespondingMessageId: true,
        messages: updated,
        infoNotice: decision == 'accepted'
            ? 'Safe Date confirmé !'
            : 'Réponse envoyée.',
      );
      ref
          .read(chatThreadsControllerProvider.notifier)
          .updateThreadLastMessage(matchId, res.replyMessage);
      return res;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        clearRespondingMessageId: true,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        clearRespondingMessageId: true,
        errorMessage: 'Impossible d’enregistrer votre réponse.',
      );
      return null;
    }
  }

  void clearNotices() {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      clearError: true,
      clearInfoNotice: true,
      clearScamAlert: true,
    );
  }

  static List<ChatMessage> _upsertMessage(
    List<ChatMessage> existing,
    ChatMessage incoming,
  ) {
    if (incoming.id.isEmpty) {
      return <ChatMessage>[...existing, incoming];
    }
    final index = existing.indexWhere((m) => m.id == incoming.id);
    if (index == -1) {
      return <ChatMessage>[...existing, incoming];
    }
    final next = List<ChatMessage>.from(existing);
    next[index] = incoming;
    return List<ChatMessage>.unmodifiable(next);
  }
}

final chatRoomControllerProvider =
    NotifierProvider.family<ChatRoomController, ChatRoomState, String>(
  ChatRoomController.new,
);
