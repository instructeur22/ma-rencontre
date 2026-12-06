import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../application/safety_controller.dart';
import '../../data/safety_models.dart';

abstract final class SafetySheetHelper {
  static const List<String> reportReasons = <String>[
    'Faux profil / Catfish',
    'Demande d’argent / Arnaque',
    'Comportement inapproprié',
    'Harcèlement',
  ];

  static Future<bool?> showReportBlockSheet(
    BuildContext context, {
    required String targetId,
    required String targetName,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AkwabaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AkwabaRadii.lg)),
      ),
      builder: (sheetContext) => _ReportBlockSheet(
        targetId: targetId,
        targetName: targetName,
      ),
    );
  }

  static Future<bool?> showSafetySheet(
    BuildContext context, {
    required String targetId,
    required String targetName,
  }) {
    return showReportBlockSheet(
      context,
      targetId: targetId,
      targetName: targetName,
    );
  }

  static Future<ReportResult?> reportUser(
    WidgetRef ref, {
    required String targetId,
    String reason = 'Comportement suspect ou arnaque',
    bool alsoBlock = true,
  }) {
    return ref.read(safetyControllerProvider.notifier).reportUser(
          targetId: targetId,
          reason: reason,
          alsoBlock: alsoBlock,
        );
  }

  static Future<bool> blockUser(
    WidgetRef ref, {
    required String targetId,
    String reason = "Bloqué par l'utilisateur",
  }) {
    return ref.read(safetyControllerProvider.notifier).blockUser(
          targetId: targetId,
          reason: reason,
        );
  }
}

class _ReportBlockSheet extends ConsumerStatefulWidget {
  const _ReportBlockSheet({
    required this.targetId,
    required this.targetName,
  });

  final String targetId;
  final String targetName;

  @override
  ConsumerState<_ReportBlockSheet> createState() => _ReportBlockSheetState();
}

class _ReportBlockSheetState extends ConsumerState<_ReportBlockSheet> {
  String _selectedReason = SafetySheetHelper.reportReasons.first;
  bool _alsoBlock = true;
  bool _isBusy = false;
  String? _error;
  final TextEditingController _detailsController = TextEditingController();

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  String _composeReason() {
    final extra = _detailsController.text.trim();
    if (extra.isEmpty) {
      return _selectedReason;
    }
    return '$_selectedReason : $extra';
  }

  Future<void> _submitReport() async {
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await ref.read(safetyControllerProvider.notifier).reportUser(
            targetId: widget.targetId,
            reason: _composeReason(),
            alsoBlock: _alsoBlock,
          );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _alsoBlock
                ? '${widget.targetName} signalé(e) et bloqué(e).'
                : '${widget.targetName} signalé(e) à Bouclier Babi.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _error = 'Impossible d’envoyer le signalement.';
      });
    }
  }

  Future<void> _submitBlockOnly() async {
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await ref.read(safetyControllerProvider.notifier).blockUser(
            targetId: widget.targetId,
            reason: "Bloqué par l'utilisateur",
          );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${widget.targetName} a été bloqué(e).'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _error = 'Impossible de bloquer ce profil.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.shield_outlined, color: AkwabaColors.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sécurité Bouclier Babi • ${widget.targetName}',
                    style: Theme.of(context).textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  onPressed: _isBusy ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Motif du signalement',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AkwabaColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SafetySheetHelper.reportReasons.map((reason) {
                final selected = _selectedReason == reason;
                return ChoiceChip(
                  label: Text(reason),
                  selected: selected,
                  onSelected: _isBusy
                      ? null
                      : (_) => setState(() => _selectedReason = reason),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _detailsController,
              enabled: !_isBusy,
              maxLength: 200,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Précisions (optionnel)',
                hintText: 'Décrivez brièvement ce qui s’est passé...',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bloquer également ce profil'),
              subtitle: const Text(
                'Vous ne verrez plus ce profil et ne recevrez plus ses messages.',
              ),
              value: _alsoBlock,
              onChanged: _isBusy
                  ? null
                  : (value) => setState(() => _alsoBlock = value),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  color: AkwabaColors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('safety_sheet_report_button'),
              style: FilledButton.styleFrom(
                backgroundColor: AkwabaColors.danger,
              ),
              onPressed: _isBusy ? null : _submitReport,
              child: Text(
                _isBusy ? 'Traitement...' : 'Signaler',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('safety_sheet_block_only_button'),
              onPressed: _isBusy ? null : _submitBlockOnly,
              child: const Text('Bloquer uniquement'),
            ),
          ],
        ),
      ),
    );
  }
}
