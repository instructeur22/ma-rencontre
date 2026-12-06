import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../payments/application/wallet_controller.dart';
import '../../../payments/data/payment_models.dart';
import '../../../payments/data/wallet_repository.dart';
import '../../../safety/presentation/widgets/safety_sheet_helper.dart';
import '../../../voice/data/voice_models.dart';
import '../../../voice/data/voice_recorder_service.dart';
import '../../../voice/presentation/widgets/voice_player_widget.dart';
import '../../application/chat_controller.dart';
import '../../data/chat_models.dart';
import '../widgets/date_invite_sheet.dart';

class ChatConversationScreen extends ConsumerStatefulWidget {
  const ChatConversationScreen({
    super.key,
    required this.matchId,
    this.initialPartner,
    this.onInsufficientCauris,
    this.showBackButton = true,
  });

  final String matchId;
  final ChatPartner? initialPartner;
  final VoidCallback? onInsufficientCauris;
  final bool showBackButton;

  @override
  ConsumerState<ChatConversationScreen> createState() =>
      _ChatConversationScreenState();
}

class _ChatConversationScreenState
    extends ConsumerState<ChatConversationScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _showGiftDrawer = false;
  bool _isRecording = false;
  int _recordingElapsedSec = 0;
  Timer? _recordTimer;
  List<CulturalGiftItem> _gifts = kFallbackCulturalGifts;
  bool _giftsFetched = false;
  ChatThreadsController? _threadsController;
  VoiceRecorderService? _recorderService;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) {
        return;
      }
      _threadsController = ref.read(chatThreadsControllerProvider.notifier);
      _recorderService = ref.read(voiceRecorderServiceProvider);
      _threadsController?.setActiveMatch(widget.matchId);
      ref
          .read(chatRoomControllerProvider(widget.matchId).notifier)
          .setInitialPartner(widget.initialPartner);
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _recordTimer = null;
    if (_isRecording) {
      unawaited(_recorderService?.cancel());
    }
    try {
      final threadsNotifier = _threadsController;
      if (threadsNotifier != null) {
        Future.microtask(() {
          try {
            threadsNotifier.setActiveMatch(null);
          } catch (_) {}
        });
      }
    } catch (_) {}
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _ensureGiftsLoaded() async {
    if (_giftsFetched) {
      return;
    }
    _giftsFetched = true;
    final cached = ref.read(walletControllerProvider).catalog?.culturalGifts;
    if (cached != null && cached.isNotEmpty) {
      if (mounted) {
        setState(() => _gifts = cached);
      }
      return;
    }
    try {
      final catalog = await ref.read(walletRepositoryProvider).getCatalog();
      if (!mounted) {
        return;
      }
      if (catalog.culturalGifts.isNotEmpty) {
        setState(() => _gifts = catalog.culturalGifts);
      }
    } catch (_) {
      // Keep kFallbackCulturalGifts on transient catalog fetch error.
    }
  }

  Future<void> _sendText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      return;
    }
    try {
      final res = await ref
          .read(chatRoomControllerProvider(widget.matchId).notifier)
          .sendText(text);
      if (!mounted || res == null) {
        return;
      }
      _textController.clear();
      _scrollToBottom();
      if (res.scamFlagged && res.scamReason.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bouclier Babi : ${res.scamReason}')),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _toggleRecording() async {
    final recorder = ref.read(voiceRecorderServiceProvider);
    _recorderService = recorder;
    if (_isRecording) {
      _recordTimer?.cancel();
      _recordTimer = null;
      setState(() {
        _isRecording = false;
      });
      try {
        final clip = await recorder.stop();
        if (!mounted || clip == null) {
          return;
        }
        await _uploadVoiceClip(clip);
      } on VoiceRecorderException catch (e) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      } catch (_) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Micro indisponible : autorisez l’accès au microphone pour envoyer un vocal.',
            ),
          ),
        );
      }
      return;
    }

    try {
      await recorder.start(
        maxDuration: const Duration(
          seconds: VoiceRecorderService.chatMaxDurationSec,
        ),
        onAutoStop: (clip) {
          if (!mounted) {
            return;
          }
          _recordTimer?.cancel();
          _recordTimer = null;
          setState(() {
            _isRecording = false;
          });
          if (clip != null) {
            unawaited(_uploadVoiceClip(clip));
          }
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _isRecording = true;
        _recordingElapsedSec = 0;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_isRecording) {
          return;
        }
        setState(() {
          _recordingElapsedSec = (_recordingElapsedSec + 1)
              .clamp(0, VoiceRecorderService.chatMaxDurationSec);
        });
      });
    } on VoiceRecorderException {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Micro indisponible : autorisez l’accès au microphone pour envoyer un vocal.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Micro indisponible : autorisez l’accès au microphone pour envoyer un vocal.',
          ),
        ),
      );
    }
  }

  Future<void> _sendDemoVoice() async {
    final clip = ref.read(voiceRecorderServiceProvider).generateDemoVoiceClip();
    await _uploadVoiceClip(clip);
  }

  Future<void> _uploadVoiceClip(RecordedClip clip) async {
    try {
      final msg = await ref
          .read(chatRoomControllerProvider(widget.matchId).notifier)
          .sendVoice(clip);
      if (!mounted || msg == null) {
        return;
      }
      _scrollToBottom();
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _sendGift(CulturalGiftItem gift) async {
    try {
      final res = await ref
          .read(chatRoomControllerProvider(widget.matchId).notifier)
          .sendGift(gift.code);
      if (!mounted || res == null) {
        return;
      }
      setState(() => _showGiftDrawer = false);
      _scrollToBottom();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cadeau culturel envoyé !')),
      );
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      if (e.isInsufficientCauris) {
        widget.onInsufficientCauris?.call();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _openDateInviteSheet() async {
    final sent = await showDateInviteSheet(
      context,
      onSend: (spotId, proposedDate, note) async {
        await ref
            .read(chatRoomControllerProvider(widget.matchId).notifier)
            .sendDateInvite(
              spotId: spotId,
              proposedDate: proposedDate,
              note: note,
            );
      },
    );
    if (!mounted) {
      return;
    }
    if (sent == true) {
      _scrollToBottom();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invitation Safe Date envoyée !')),
      );
    }
  }

  Future<void> _respondToDateInvite(
    ChatMessage msg,
    String decision,
  ) async {
    try {
      final res = await ref
          .read(chatRoomControllerProvider(widget.matchId).notifier)
          .respondDateInvite(messageId: msg.id, decision: decision);
      if (!mounted || res == null) {
        return;
      }
      _scrollToBottom();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == 'accepted' ? 'Safe Date confirmé !' : 'Réponse envoyée.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _openSafetySheet(ChatPartner partner) async {
    final removed = await SafetySheetHelper.showReportBlockSheet(
      context,
      targetId: partner.id,
      targetName: partner.name,
    );
    if (!mounted) {
      return;
    }
    if (removed == true) {
      ref
          .read(chatThreadsControllerProvider.notifier)
          .removeBlockedMatch(widget.matchId);
      if (widget.showBackButton) {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        } else {
          GoRouter.maybeOf(context)?.go('/chat');
        }
      }
    }
  }

  void _handleBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    GoRouter.maybeOf(context)?.go('/chat');
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final roomState = ref.watch(chatRoomControllerProvider(widget.matchId));
    final authState = ref.watch(authControllerProvider);
    final appConfig = ref.watch(appConfigProvider);
    final currentUserId = authState.user?.id ?? '';
    final partner = roomState.partner ?? widget.initialPartner;

    return Scaffold(
      backgroundColor: AkwabaColors.chatStream,
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        leadingWidth: widget.showBackButton ? 40 : null,
        leading: widget.showBackButton
            ? IconButton(
                key: const Key('chat_back_button'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: const Icon(Icons.arrow_back, size: 20),
                tooltip: 'Retour',
                onPressed: _handleBack,
              )
            : null,
        titleSpacing: widget.showBackButton ? 0 : 16,
        title: _PartnerHeaderTitle(
          partner: partner,
          appConfig: appConfig,
        ),
        actions: <Widget>[
          if (partner != null && partner.id.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                key: const Key('chat_report_block_button'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _openSafetySheet(partner),
                icon: const Icon(
                  Icons.shield_outlined,
                  size: 15,
                  color: AkwabaColors.danger,
                ),
                label: const Text(
                  'Signaler / Bloquer',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AkwabaColors.danger,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (roomState.anyScamFlagged)
            Container(
              key: const Key('chat_scam_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: AkwabaColors.scamBg,
                border: Border(
                  bottom: BorderSide(color: AkwabaColors.scamBorder),
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: AkwabaColors.scamInk,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      kBouclierBabiBannerText,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AkwabaColors.scamInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: roomState.isLoading && roomState.messages.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AkwabaColors.terracotta,
                    ),
                  )
                : roomState.errorMessage != null && roomState.messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                roomState.errorMessage!,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: () => ref
                                    .read(
                                      chatRoomControllerProvider(widget.matchId)
                                          .notifier,
                                    )
                                    .loadMessages(
                                      fallbackPartner: widget.initialPartner,
                                    ),
                                child: const Text('Réessayer'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        itemCount: roomState.messages.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final msg = roomState.messages[index];
                          final isMe = msg.senderId == currentUserId;
                          return _ChatMessageBubble(
                            message: msg,
                            isMe: isMe,
                            appConfig: appConfig,
                            isRespondingDate:
                                roomState.respondingMessageId == msg.id,
                            onRespondDate: (decision) =>
                                _respondToDateInvite(msg, decision),
                          );
                        },
                      ),
          ),
          if (roomState.isPartnerTyping)
            Container(
              key: const Key('chat_typing_indicator'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: AkwabaColors.surfaceTinted,
              child: Text(
                (partner?.name.trim().isNotEmpty ?? false)
                    ? "${partner!.name} est en train d'écrire..."
                    : "Votre match est en train d'écrire...",
                style: const TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w600,
                  color: AkwabaColors.lagoon,
                ),
              ),
            ),
          if (_showGiftDrawer)
            _CulturalGiftsDrawer(
              gifts: _gifts,
              isSending: roomState.isSendingGift,
              onSelectGift: _sendGift,
              onClose: () => setState(() => _showGiftDrawer = false),
            ),
          Container(
            decoration: const BoxDecoration(
              color: AkwabaColors.surface,
              border: Border(
                top: BorderSide(color: AkwabaColors.border),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        ...BabiIcebreaker.presets.map((chip) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              key: Key('icebreaker_chip_${chip.label}'),
                              avatar: const Icon(
                                Icons.auto_awesome_outlined,
                                size: 15,
                                color: AkwabaColors.terracotta,
                              ),
                              label: Text(
                                chip.label,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onPressed: () {
                                _textController.text = chip.text;
                                _textController.selection =
                                    TextSelection.collapsed(
                                  offset: chip.text.length,
                                );
                                ref
                                    .read(
                                      chatRoomControllerProvider(widget.matchId)
                                          .notifier,
                                    )
                                    .onComposerChanged(chip.text);
                              },
                            ),
                          );
                        }),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            key: const Key('chat_gift_drawer_button'),
                            avatar: const Icon(
                              Icons.card_giftcard_outlined,
                              size: 15,
                              color: AkwabaColors.gold,
                            ),
                            label: const Text(
                              'Offrir un cadeau',
                              style: TextStyle(fontSize: 12),
                            ),
                            onPressed: () {
                              setState(
                                () => _showGiftDrawer = !_showGiftDrawer,
                              );
                              if (_showGiftDrawer) {
                                unawaited(_ensureGiftsLoaded());
                              }
                            },
                          ),
                        ),
                        ActionChip(
                          key: const Key('chat_date_invite_button'),
                          avatar: const Icon(
                            Icons.place_outlined,
                            size: 15,
                            color: AkwabaColors.lagoon,
                          ),
                          label: const Text(
                            'Proposer un Safe Date',
                            style: TextStyle(fontSize: 12),
                          ),
                          onPressed: roomState.isSendingDateInvite
                              ? null
                              : _openDateInviteSheet,
                        ),
                        if (authState.publicConfig.demoEnabled &&
                            !_isRecording) ...<Widget>[
                          const SizedBox(width: 6),
                          ActionChip(
                            key: const Key('chat_demo_voice_button'),
                            avatar: const Icon(
                              Icons.graphic_eq_rounded,
                              size: 15,
                              color: AkwabaColors.terracotta,
                            ),
                            label: const Text(
                              'Vocal démo',
                              style: TextStyle(fontSize: 12),
                            ),
                            onPressed: roomState.isSendingVoice
                                ? null
                                : _sendDemoVoice,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_isRecording)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AkwabaColors.terracottaSoft,
                          borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.mic,
                              size: 18,
                              color: AkwabaColors.terracotta,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Enregistrement vocal • ${FrenchFormatters.formatDuration(_recordingElapsedSec)} / 1:00',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AkwabaColors.terracottaDeep,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      OutlinedButton.icon(
                        key: const Key('chat_voice_record_button'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          foregroundColor: _isRecording
                              ? AkwabaColors.danger
                              : AkwabaColors.ink,
                          side: BorderSide(
                            color: _isRecording
                                ? AkwabaColors.danger
                                : AkwabaColors.borderStrong,
                          ),
                        ),
                        onPressed:
                            roomState.isSendingVoice ? null : _toggleRecording,
                        icon: Icon(
                          _isRecording
                              ? Icons.stop_rounded
                              : Icons.mic_none_rounded,
                          size: 16,
                        ),
                        label: Text(
                          _isRecording ? 'Stop' : 'Vocal',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          key: const Key('chat_message_input'),
                          controller: _textController,
                          minLines: 1,
                          maxLines: 3,
                          maxLength: 2000,
                          onChanged: (value) => ref
                              .read(
                                chatRoomControllerProvider(widget.matchId)
                                    .notifier,
                              )
                              .onComposerChanged(value),
                          decoration: const InputDecoration(
                            counterText: '',
                            hintText:
                                'Écrivez votre message en toute sécurité...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      FilledButton(
                        key: const Key('chat_send_button'),
                        style: FilledButton.styleFrom(
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        onPressed: roomState.isSendingText ? null : _sendText,
                        child: roomState.isSendingText
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Envoyer', style: TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PartnerHeaderTitle extends StatelessWidget {
  const _PartnerHeaderTitle({
    required this.partner,
    required this.appConfig,
  });

  final ChatPartner? partner;
  final AppConfig appConfig;

  @override
  Widget build(BuildContext context) {
    if (partner == null) {
      return const Text('Salon Privé');
    }
    final resolvedAvatar = appConfig.resolveMediaUrl(partner!.avatarUrl);
    final location =
        partner!.commune.isNotEmpty ? partner!.commune : partner!.city;
    final badgeText = partner!.verified225 ? 'Vérifié 225 ✓' : 'Membre';
    final statusPrefix = partner!.onlineStatus ? 'En ligne • ' : '';

    return Row(
      children: <Widget>[
        CircleAvatar(
          radius: 14,
          backgroundColor: AkwabaColors.terracottaSoft,
          backgroundImage: resolvedAvatar != null
              ? CachedNetworkImageProvider(resolvedAvatar)
              : null,
          child: resolvedAvatar == null
              ? Text(
                  partner!.name.isNotEmpty
                      ? partner!.name.substring(0, 1).toUpperCase()
                      : 'A',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AkwabaColors.terracottaDeep,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '${partner!.name}, ${partner!.age}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AkwabaColors.ink,
                ),
              ),
              Text(
                '$statusPrefix$location • $badgeText',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AkwabaColors.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChatMessageBubble extends StatelessWidget {
  const _ChatMessageBubble({
    required this.message,
    required this.isMe,
    required this.appConfig,
    required this.isRespondingDate,
    required this.onRespondDate,
  });

  final ChatMessage message;
  final bool isMe;
  final AppConfig appConfig;
  final bool isRespondingDate;
  final void Function(String decision) onRespondDate;

  @override
  Widget build(BuildContext context) {
    final align = isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final timeStr = FrenchFormatters.formatTimeShort(message.createdAt);

    return Column(
      crossAxisAlignment: align,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 290),
          child: _buildBody(context),
        ),
        if (message.scamFlagged) ...<Widget>[
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 290),
            child: Container(
              key: Key('msg_scam_note_${message.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AkwabaColors.scamBg,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                border: Border.all(color: AkwabaColors.scamBorder),
              ),
              child: Text(
                'Bouclier Babi : ${message.scamReason}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AkwabaColors.scamInk,
                ),
              ),
            ),
          ),
        ],
        if (timeStr.isNotEmpty) ...<Widget>[
          const SizedBox(height: 2),
          Text(
            timeStr,
            style: const TextStyle(
              fontSize: 10.5,
              color: AkwabaColors.inkMuted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (message.type) {
      case ChatMessageType.voice:
        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isMe ? AkwabaColors.terracotta : AkwabaColors.surface,
            borderRadius: BorderRadius.circular(AkwabaRadii.md),
            border: isMe ? null : Border.all(color: AkwabaColors.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 276),
            child: VoicePlayerWidget(
              trackId: message.id,
              voiceUrl: message.mediaUrl,
              durationSec: message.durationSec > 0 ? message.durationSec : 1,
              label: 'Note vocale',
              lightMode: !isMe,
            ),
          ),
        );

      case ChatMessageType.gift:
        final gift = message.giftMeta;
        final title = gift?.name ?? 'Cadeau culturel AKWABA';
        final emoji = gift?.emoji ?? '🎁';
        final subtitle = (gift != null && gift.message.isNotEmpty)
            ? gift.message
            : message.content;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AkwabaColors.goldSoft,
            borderRadius: BorderRadius.circular(AkwabaRadii.md),
            border: Border.all(color: AkwabaColors.gold.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AkwabaColors.ink,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AkwabaColors.inkSoft,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );

      case ChatMessageType.dateInvite:
        final invite = message.dateInviteMeta;
        if (invite == null) {
          return _buildTextBubble();
        }
        return _DateInviteCard(
          messageId: message.id,
          invite: invite,
          isMe: isMe,
          appConfig: appConfig,
          isResponding: isRespondingDate,
          onRespond: onRespondDate,
        );

      case ChatMessageType.text:
        return _buildTextBubble();
    }
  }

  Widget _buildTextBubble() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMe ? AkwabaColors.terracotta : AkwabaColors.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(AkwabaRadii.md),
          topRight: const Radius.circular(AkwabaRadii.md),
          bottomLeft: Radius.circular(isMe ? AkwabaRadii.md : 4),
          bottomRight: Radius.circular(isMe ? 4 : AkwabaRadii.md),
        ),
        border: isMe ? null : Border.all(color: AkwabaColors.border),
      ),
      child: Text(
        message.content,
        style: TextStyle(
          fontSize: 14,
          height: 1.35,
          color: isMe ? Colors.white : AkwabaColors.ink,
        ),
      ),
    );
  }
}

class _DateInviteCard extends StatelessWidget {
  const _DateInviteCard({
    required this.messageId,
    required this.invite,
    required this.isMe,
    required this.appConfig,
    required this.isResponding,
    required this.onRespond,
  });

  final String messageId;
  final DateInviteMetadata invite;
  final bool isMe;
  final AppConfig appConfig;
  final bool isResponding;
  final void Function(String decision) onRespond;

  @override
  Widget build(BuildContext context) {
    final resolvedImage = appConfig.resolveMediaUrl(invite.spotImageUrl);
    final String statusLabel;
    final Color statusBg;
    final Color statusFg;
    if (invite.isAccepted) {
      statusLabel = 'Accepté ✓';
      statusBg = AkwabaColors.lagoonSoft;
      statusFg = AkwabaColors.lagoon;
    } else if (invite.isDeclined) {
      statusLabel = 'À replanifier';
      statusBg = AkwabaColors.dangerBg;
      statusFg = AkwabaColors.dangerDark;
    } else {
      statusLabel = 'En attente';
      statusBg = AkwabaColors.goldSoft;
      statusFg = AkwabaColors.ink;
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (resolvedImage != null)
            SizedBox(
              height: 108,
              child: CachedNetworkImage(
                imageUrl: resolvedImage,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  color: AkwabaColors.warm,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.place_outlined,
                    size: 30,
                    color: AkwabaColors.terracotta,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Invitation Safe Date',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AkwabaColors.terracottaDeep,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  invite.spotName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AkwabaColors.ink,
                  ),
                ),
                if (invite.spotCommune.isNotEmpty)
                  Text(
                    invite.spotCommune,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AkwabaColors.inkSoft,
                    ),
                  ),
                if (invite.proposedDate.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: AkwabaColors.terracotta,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          invite.proposedDate,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AkwabaColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (invite.note.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    '« ${invite.note} »',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      color: AkwabaColors.inkSoft,
                    ),
                  ),
                ],
                if (invite.perkAkwaba.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AkwabaColors.lagoonSoft,
                      borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                    ),
                    child: Text(
                      invite.perkAkwaba,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AkwabaColors.lagoon,
                      ),
                    ),
                  ),
                ],
                if (invite.isPending && !isMe) ...<Widget>[
                  const SizedBox(height: 10),
                  FilledButton(
                    key: Key('date_invite_accept_$messageId'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AkwabaColors.lagoon,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onPressed:
                        isResponding ? null : () => onRespond('accepted'),
                    child: const Text(
                      'Accepter ce Safe Date ✓',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton(
                    key: Key('date_invite_decline_$messageId'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    onPressed:
                        isResponding ? null : () => onRespond('declined'),
                    child: const Text(
                      'Autre créneau',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CulturalGiftsDrawer extends StatelessWidget {
  const _CulturalGiftsDrawer({
    required this.gifts,
    required this.isSending,
    required this.onSelectGift,
    required this.onClose,
  });

  final List<CulturalGiftItem> gifts;
  final bool isSending;
  final void Function(CulturalGiftItem gift) onSelectGift;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('cultural_gifts_drawer'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: AkwabaColors.goldSoft,
        border: Border(
          top: BorderSide(color: AkwabaColors.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Cadeaux culturels AKWABA',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AkwabaColors.ink,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: gifts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final gift = gifts[index];
                return InkWell(
                  key: Key('gift_item_${gift.code}'),
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  onTap: isSending ? null : () => onSelectGift(gift),
                  child: Container(
                    width: 136,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AkwabaColors.surface,
                      borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                      border: Border.all(color: AkwabaColors.borderStrong),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(gift.emoji, style: const TextStyle(fontSize: 22)),
                        const SizedBox(height: 3),
                        Text(
                          gift.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AkwabaColors.ink,
                          ),
                        ),
                        Text(
                          '${gift.costCauris} Cauris',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AkwabaColors.terracottaDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
