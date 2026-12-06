import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../auth/application/auth_controller.dart';
import '../../application/chat_controller.dart';
import '../../data/chat_models.dart';

Future<DirectDmResult?> showDirectMessageDialog(
  BuildContext context, {
  required DirectDmTarget target,
  String initialMessage = '',
  VoidCallback? onInsufficientCauris,
  void Function(String matchId)? onSentOpenChat,
}) {
  return showDialog<DirectDmResult>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => DirectMessageDialog(
      target: target,
      initialMessage: initialMessage,
      onInsufficientCauris: onInsufficientCauris,
      onSentOpenChat: onSentOpenChat,
    ),
  );
}

class DirectMessageDialog extends ConsumerStatefulWidget {
  const DirectMessageDialog({
    super.key,
    required this.target,
    this.initialMessage = '',
    this.onInsufficientCauris,
    this.onSentOpenChat,
  });

  final DirectDmTarget target;
  final String initialMessage;
  final VoidCallback? onInsufficientCauris;
  final void Function(String matchId)? onSentOpenChat;

  @override
  ConsumerState<DirectMessageDialog> createState() =>
      _DirectMessageDialogState();
}

class _DirectMessageDialogState extends ConsumerState<DirectMessageDialog> {
  late final TextEditingController _controller;
  bool _isSending = false;
  String? _errorMessage;
  bool _isBouclierAlert = false;
  bool _isInsufficientCauris = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialMessage);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSending) {
      return;
    }
    final content = _controller.text.trim();
    if (content.isEmpty) {
      setState(() {
        _errorMessage = 'Le message ne peut pas être vide.';
        _isBouclierAlert = false;
        _isInsufficientCauris = false;
      });
      return;
    }

    setState(() {
      _isSending = true;
      _errorMessage = null;
      _isBouclierAlert = false;
      _isInsufficientCauris = false;
    });

    try {
      final result =
          await ref.read(chatThreadsControllerProvider.notifier).sendDirectDm(
                targetId: widget.target.id,
                content: content,
              );
      if (!mounted) {
        return;
      }
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop(result);
      messenger?.showSnackBar(
        const SnackBar(content: Text('DM Direct envoyé !')),
      );
      widget.onSentOpenChat?.call(result.matchId);
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSending = false;
        _isBouclierAlert = e.isBouclierBlocked;
        _isInsufficientCauris = e.isInsufficientCauris;
        _errorMessage = e.isBouclierBlocked && !e.message.startsWith('Bouclier Babi')
            ? 'Bouclier Babi : ${e.message}'
            : e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSending = false;
        _isBouclierAlert = false;
        _isInsufficientCauris = false;
        _errorMessage = 'Impossible d’envoyer le DM Direct pour le moment.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final isVip = user?.subscriptionTier == 'diaspora_vip';
    final subtitle = widget.target.commune.trim().isNotEmpty
        ? 'Écrivez directement à ${widget.target.name} (${widget.target.commune}) avant même un match.'
        : 'Écrivez directement à ${widget.target.name} avant même un match.';

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      backgroundColor: AkwabaColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AkwabaRadii.lg),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      title: Row(
        children: <Widget>[
          const Icon(
            Icons.mark_chat_unread_outlined,
            color: AkwabaColors.terracotta,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Envoyer un DM Direct avant match',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            onPressed: _isSending ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isVip ? AkwabaColors.lagoonSoft : AkwabaColors.goldSoft,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(
                    color: isVip
                        ? AkwabaColors.lagoon.withValues(alpha: 0.3)
                        : AkwabaColors.border,
                  ),
                ),
                child: Text(
                  isVip
                      ? 'Gratuit avec votre Pass Diaspora VIP. La réponse de votre interlocuteur reste toujours 100 % gratuite.'
                      : 'Coût : 100 Cauris (gratuit avec Pass Diaspora VIP). La réponse de votre interlocuteur reste toujours 100 % gratuite.',
                  key: const Key('dm_direct_cost_banner'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isVip ? AkwabaColors.lagoon : AkwabaColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('dm_direct_text_field'),
                controller: _controller,
                enabled: !_isSending,
                maxLength: 2000,
                maxLines: 4,
                minLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Écrivez un message personnalisé et respectueux...',
                ),
              ),
              if (_errorMessage != null) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  key: Key(
                    _isBouclierAlert
                        ? 'dm_direct_bouclier_alert'
                        : 'dm_direct_error_alert',
                  ),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _isBouclierAlert
                        ? AkwabaColors.scamBg
                        : AkwabaColors.dangerBg,
                    borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                    border: Border.all(
                      color: _isBouclierAlert
                          ? AkwabaColors.scamBorder
                          : AkwabaColors.dangerBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            _isBouclierAlert
                                ? Icons.shield_outlined
                                : Icons.error_outline_rounded,
                            size: 18,
                            color: _isBouclierAlert
                                ? AkwabaColors.scamInk
                                : AkwabaColors.dangerDark,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _isBouclierAlert
                                    ? AkwabaColors.scamInk
                                    : AkwabaColors.dangerDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_isInsufficientCauris &&
                          widget.onInsufficientCauris != null) ...<Widget>[
                        const SizedBox(height: 8),
                        OutlinedButton(
                          key: const Key('dm_direct_recharge_button'),
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onInsufficientCauris?.call();
                          },
                          child: const Text('Recharger des Cauris'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            OutlinedButton(
              onPressed: _isSending ? null : () => Navigator.of(context).pop(),
              child: const Text('Annuler'),
            ),
            FilledButton(
              key: const Key('dm_direct_submit_button'),
              onPressed: _isSending ? null : _submit,
              child: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      isVip
                          ? 'Envoyer le DM (Gratuit VIP)'
                          : 'Envoyer le DM (100 Cauris)',
                    ),
            ),
          ],
        ),
      ],
    );
  }
}
