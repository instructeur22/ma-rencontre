import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../application/chat_controller.dart';
import '../../data/chat_models.dart';
import 'chat_conversation_screen.dart';

class ChatTabScreen extends ConsumerStatefulWidget {
  const ChatTabScreen({
    super.key,
    this.initialMatchId,
    this.onOpenConversation,
    this.onInsufficientCauris,
    this.onGoDiscover,
  });

  final String? initialMatchId;
  final void Function(MatchThread thread)? onOpenConversation;
  final VoidCallback? onInsufficientCauris;
  final VoidCallback? onGoDiscover;

  @override
  ConsumerState<ChatTabScreen> createState() => _ChatTabScreenState();
}

class _ChatTabScreenState extends ConsumerState<ChatTabScreen> {
  String? _selectedMatchId;
  bool _handledInitialMatch = false;

  @override
  void initState() {
    super.initState();
    _selectedMatchId = widget.initialMatchId;
  }

  @override
  void didUpdateWidget(covariant ChatTabScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialMatchId != null &&
        widget.initialMatchId != oldWidget.initialMatchId) {
      _selectedMatchId = widget.initialMatchId;
      _handledInitialMatch = false;
    }
  }

  void _openThread(MatchThread thread) {
    if (widget.onOpenConversation != null) {
      widget.onOpenConversation!(thread);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatConversationScreen(
          matchId: thread.id,
          initialPartner: thread.partner,
          onInsufficientCauris: widget.onInsufficientCauris,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatThreadsControllerProvider);
    final appConfig = ref.watch(appConfigProvider);

    if (!_handledInitialMatch &&
        widget.initialMatchId != null &&
        widget.initialMatchId!.isNotEmpty &&
        !state.isLoading) {
      _handledInitialMatch = true;
      MatchThread? matched;
      for (final thread in state.threads) {
        if (thread.id == widget.initialMatchId) {
          matched = thread;
          break;
        }
      }
      if (matched != null) {
        final target = matched;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }
          if (MediaQuery.of(context).size.width < 760) {
            _openThread(target);
          } else {
            setState(() => _selectedMatchId = target.id);
          }
        });
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        final listPane = _ThreadsListPane(
          state: state,
          appConfig: appConfig,
          selectedMatchId: isWide ? _selectedMatchId : null,
          onRefresh: () =>
              ref.read(chatThreadsControllerProvider.notifier).refresh(),
          onTapThread: (thread) {
            if (isWide && widget.onOpenConversation == null) {
              setState(() => _selectedMatchId = thread.id);
            } else {
              _openThread(thread);
            }
          },
          onGoDiscover: widget.onGoDiscover,
        );

        if (!isWide) {
          return listPane;
        }

        MatchThread? activeThread;
        for (final t in state.threads) {
          if (t.id == _selectedMatchId) {
            activeThread = t;
            break;
          }
        }

        return Row(
          children: <Widget>[
            SizedBox(width: 320, child: listPane),
            const VerticalDivider(width: 1),
            Expanded(
              child: activeThread == null
                  ? const Center(
                      child: Text(
                        'Sélectionnez une conversation',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AkwabaColors.inkSoft,
                        ),
                      ),
                    )
                  : ChatConversationScreen(
                      key: ValueKey<String>(activeThread.id),
                      matchId: activeThread.id,
                      initialPartner: activeThread.partner,
                      onInsufficientCauris: widget.onInsufficientCauris,
                      showBackButton: false,
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _ThreadsListPane extends StatelessWidget {
  const _ThreadsListPane({
    required this.state,
    required this.appConfig,
    required this.selectedMatchId,
    required this.onRefresh,
    required this.onTapThread,
    this.onGoDiscover,
  });

  final ChatThreadsState state;
  final AppConfig appConfig;
  final String? selectedMatchId;
  final Future<void> Function() onRefresh;
  final void Function(MatchThread thread) onTapThread;
  final VoidCallback? onGoDiscover;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AkwabaColors.terracotta,
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Conversations',
                  style: Theme.of(context).textTheme.headlineSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (state.unreadTotal > 0)
                Container(
                  key: const Key('chat_unread_total_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AkwabaColors.terracotta,
                    borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                  ),
                  child: Text(
                    '${state.unreadTotal} non lu${state.unreadTotal > 1 ? 's' : ''}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (state.isLoading && state.threads.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: CircularProgressIndicator(
                  color: AkwabaColors.terracotta,
                ),
              ),
            )
          else if (state.errorMessage != null && state.threads.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    Text(state.errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: onRefresh,
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              ),
            )
          else if (state.threads.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: <Widget>[
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 36,
                      color: AkwabaColors.terracotta,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Aucun match pour l’instant.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AkwabaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Likez des profils dans Découvrir ou proposez une sortie dans Ce Soir.',
                      textAlign: TextAlign.center,
                    ),
                    if (onGoDiscover != null) ...<Widget>[
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: onGoDiscover,
                        child: const Text('Découvrir des profils'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            ...state.threads.map((thread) {
              final isSelected = thread.id == selectedMatchId;
              final isTyping = state.typingByMatchId[thread.id] == true;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ThreadTile(
                  thread: thread,
                  appConfig: appConfig,
                  isSelected: isSelected,
                  isTyping: isTyping,
                  onTap: () => onTapThread(thread),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({
    required this.thread,
    required this.appConfig,
    required this.isSelected,
    required this.isTyping,
    required this.onTap,
  });

  final MatchThread thread;
  final AppConfig appConfig;
  final bool isSelected;
  final bool isTyping;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final partner = thread.partner;
    final resolvedAvatar = appConfig.resolveMediaUrl(partner.avatarUrl);
    final preview = isTyping
        ? "${partner.name} est en train d'écrire..."
        : (thread.lastMessage?.previewText ?? 'Démarrez l’échange...');
    final timeStr = FrenchFormatters.formatTimeShort(
      thread.lastMessage?.createdAt ?? thread.createdAt,
    );

    return Card(
      color: isSelected ? AkwabaColors.terracottaSoft : AkwabaColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AkwabaRadii.md),
        side: BorderSide(
          color: isSelected ? AkwabaColors.terracotta : AkwabaColors.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        key: Key('chat_thread_${thread.id}'),
        borderRadius: BorderRadius.circular(AkwabaRadii.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Stack(
                children: <Widget>[
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AkwabaColors.warm,
                    backgroundImage: resolvedAvatar != null
                        ? CachedNetworkImageProvider(resolvedAvatar)
                        : null,
                    child: resolvedAvatar == null
                        ? Text(
                            partner.name.isNotEmpty
                                ? partner.name.substring(0, 1).toUpperCase()
                                : 'A',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AkwabaColors.terracottaDeep,
                            ),
                          )
                        : null,
                  ),
                  if (partner.onlineStatus)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: AkwabaColors.onlinePulse,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${partner.name}, ${partner.age}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AkwabaColors.ink,
                            ),
                          ),
                        ),
                        if (thread.compatibilityScore > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AkwabaColors.lagoonSoft,
                              borderRadius:
                                  BorderRadius.circular(AkwabaRadii.pill),
                            ),
                            child: Text(
                              '${thread.compatibilityScore}%',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AkwabaColors.lagoon,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontStyle:
                                  isTyping ? FontStyle.italic : FontStyle.normal,
                              fontWeight: thread.unreadCount > 0 || isTyping
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: isTyping
                                  ? AkwabaColors.lagoon
                                  : AkwabaColors.inkSoft,
                            ),
                          ),
                        ),
                        if (timeStr.isNotEmpty) ...<Widget>[
                          const SizedBox(width: 6),
                          Text(
                            timeStr,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AkwabaColors.inkMuted,
                            ),
                          ),
                        ],
                        if (thread.unreadCount > 0) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AkwabaColors.terracotta,
                              borderRadius:
                                  BorderRadius.circular(AkwabaRadii.pill),
                            ),
                            child: Text(
                              '${thread.unreadCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
