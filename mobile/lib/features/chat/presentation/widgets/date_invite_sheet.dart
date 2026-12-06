import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../dates/data/dates_models.dart';
import '../../../dates/data/dates_repository.dart';
import '../../data/chat_models.dart';

Future<bool?> showDateInviteSheet(
  BuildContext context, {
  required Future<void> Function(String spotId, String proposedDate, String note)
      onSend,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => DateInviteSheet(onSend: onSend),
  );
}

class DateInviteSheet extends ConsumerStatefulWidget {
  const DateInviteSheet({
    super.key,
    required this.onSend,
  });

  final Future<void> Function(String spotId, String proposedDate, String note)
      onSend;

  @override
  ConsumerState<DateInviteSheet> createState() => _DateInviteSheetState();
}

class _DateInviteSheetState extends ConsumerState<DateInviteSheet> {
  final TextEditingController _dateController = TextEditingController(
    text: DateInviteSlotPreset.defaultProposedDate,
  );
  final TextEditingController _noteController = TextEditingController();

  List<SafeDateSpot> _spots = const <SafeDateSpot>[];
  String? _selectedSpotId;
  bool _isLoadingSpots = true;
  bool _isSending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadSpots);
  }

  @override
  void dispose() {
    _dateController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadSpots() async {
    try {
      final res = await ref.read(datesRepositoryProvider).fetchSpots();
      if (!mounted) {
        return;
      }
      setState(() {
        _spots = res.spots;
        _selectedSpotId = res.spots.isNotEmpty ? res.spots.first.id : null;
        _isLoadingSpots = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoadingSpots = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoadingSpots = false;
        _error = 'Impossible de charger les lieux Safe Date vérifiés.';
      });
    }
  }

  Future<void> _submit() async {
    final spotId = _selectedSpotId;
    if (_isSending || spotId == null || spotId.isEmpty) {
      return;
    }
    final proposedDate = _dateController.text.trim().isEmpty
        ? DateInviteSlotPreset.defaultProposedDate
        : _dateController.text.trim();
    final note = _noteController.text.trim();

    setState(() {
      _isSending = true;
      _error = null;
    });

    try {
      await widget.onSend(spotId, proposedDate, note);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSending = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSending = false;
        _error = 'Impossible d’envoyer l’invitation Safe Date.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AkwabaColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AkwabaRadii.lg)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AkwabaColors.borderStrong,
                  borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Rencontre réelle sécurisée • Abidjan & Assinie',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AkwabaColors.terracottaDeep,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Proposer un Safe Date vérifié',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 14),
            if (_isLoadingSpots)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AkwabaColors.terracotta,
                  ),
                ),
              )
            else ...<Widget>[
              if (_spots.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: const Key('date_invite_spot_dropdown'),
                  initialValue: _selectedSpotId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Lieu partenaire vérifié',
                  ),
                  items: _spots.map((spot) {
                    return DropdownMenuItem<String>(
                      value: spot.id,
                      child: Text(
                        '${spot.name} (${spot.commune})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(growable: false),
                  onChanged: _isSending
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _selectedSpotId = value);
                          }
                        },
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AkwabaColors.warm,
                    borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  ),
                  child: const Text(
                    'Aucun lieu partenaire disponible pour le moment.',
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                'Jour & créneau proposé',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: DateInviteSlotPreset.presets.map((preset) {
                  return ActionChip(
                    key: Key('date_invite_preset_${preset.label}'),
                    label: Text(preset.label),
                    onPressed: _isSending
                        ? null
                        : () => setState(
                              () => _dateController.text = preset.value,
                            ),
                  );
                }).toList(growable: false),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('date_invite_date_field'),
                controller: _dateController,
                enabled: !_isSending,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Jour & créneau proposé',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('date_invite_note_field'),
                controller: _noteController,
                enabled: !_isSending,
                maxLength: 240,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Mot personnel (optionnel)',
                  hintText:
                      "Ex : L'endroit est public et posé, ça te dit qu'on s'y retrouve ?",
                ),
              ),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AkwabaColors.dangerBg,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(color: AkwabaColors.dangerBorder),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AkwabaColors.dangerDark,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _isSending ? null : () => Navigator.of(context).pop(),
                    child: const Text('Annuler'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    key: const Key('date_invite_submit_button'),
                    onPressed: (_isSending ||
                            _isLoadingSpots ||
                            _selectedSpotId == null)
                        ? null
                        : _submit,
                    child: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            "Envoyer l'invitation Safe Date",
                            overflow: TextOverflow.ellipsis,
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
