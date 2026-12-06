import 'package:flutter/material.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../data/discover_models.dart';

Future<String?> showReactionNoteModal(
  BuildContext context, {
  required PublicProfile profile,
  required String quotedText,
  required String suggestedReply,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AkwabaColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AkwabaRadii.lg)),
    ),
    builder: (sheetContext) => _ReactionNoteSheet(
      profile: profile,
      quotedText: quotedText,
      suggestedReply: suggestedReply,
    ),
  );
}

class _ReactionNoteSheet extends StatefulWidget {
  const _ReactionNoteSheet({
    required this.profile,
    required this.quotedText,
    required this.suggestedReply,
  });

  final PublicProfile profile;
  final String quotedText;
  final String suggestedReply;

  @override
  State<_ReactionNoteSheet> createState() => _ReactionNoteSheetState();
}

class _ReactionNoteSheetState extends State<_ReactionNoteSheet> {
  late final TextEditingController _controller;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.suggestedReply);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() {
        _validationError = 'Veuillez écrire un mot d\'accroche.';
      });
      return;
    }
    Navigator.of(context).pop(text.length > 280 ? text.substring(0, 280) : text);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Réaction contextuelle • Gratuite avec un Like',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AkwabaColors.terracotta,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Réagir au profil de ${widget.profile.name}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Fermer',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AkwabaColors.warm,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                border: Border.all(color: AkwabaColors.border),
              ),
              child: Text(
                '"${widget.quotedText}"',
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  color: AkwabaColors.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('reaction_note_input'),
              controller: _controller,
              maxLength: 280,
              maxLines: 3,
              decoration: InputDecoration(
                labelText:
                    'Votre mot d\'accroche (envoyé automatiquement s\'il y a match)',
                hintText: 'Ex : Moi aussi ! Quel est ton spot préféré à Cocody ?',
                errorText: _validationError,
              ),
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.end,
              children: <Widget>[
                OutlinedButton(
                  key: const Key('reaction_cancel_button'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  key: const Key('reaction_submit_button'),
                  onPressed: _submit,
                  child: const Text('Aimer & envoyer la réaction'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
