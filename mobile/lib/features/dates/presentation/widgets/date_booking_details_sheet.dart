import 'package:flutter/material.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../data/dates_models.dart';

class DateBookingDraft {
  const DateBookingDraft({
    required this.guestsCount,
    required this.bookingDate,
  });

  final int guestsCount;
  final String bookingDate;
}

Future<DateBookingDraft?> showDateBookingDetailsSheet(
  BuildContext context, {
  required SafeDateSpot spot,
}) {
  return showModalBottomSheet<DateBookingDraft>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _DateBookingDetailsSheet(spot: spot),
  );
}

class _DateBookingDetailsSheet extends StatefulWidget {
  const _DateBookingDetailsSheet({required this.spot});

  final SafeDateSpot spot;

  @override
  State<_DateBookingDetailsSheet> createState() =>
      _DateBookingDetailsSheetState();
}

class _DateBookingDetailsSheetState extends State<_DateBookingDetailsSheet> {
  int _guestsCount = 2;
  late final TextEditingController _dateController;

  static const List<String> _datePresets = <String>[
    'Ce week-end',
    'Vendredi • 19h30',
    'Samedi • 17h30',
    'Dimanche • 11h30',
  ];

  @override
  void initState() {
    super.initState();
    final initialDate = widget.spot.nextEventDate.trim().isNotEmpty
        ? widget.spot.nextEventDate.trim()
        : 'Ce week-end';
    _dateController = TextEditingController(text: initialDate);
  }

  @override
  void dispose() {
    _dateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalXof = widget.spot.ticketPriceXof * _guestsCount;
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
              'Pass Safe Date • ${widget.spot.commune}',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AkwabaColors.terracottaDeep,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.spot.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (widget.spot.perkAkwaba.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AkwabaColors.lagoonSoft,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(
                    color: AkwabaColors.lagoon.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  widget.spot.perkAkwaba,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AkwabaColors.lagoon,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Nombre de personnes (1 à 6)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List<Widget>.generate(6, (index) {
                final count = index + 1;
                final selected = _guestsCount == count;
                return ChoiceChip(
                  key: Key('booking_guests_$count'),
                  label: Text('$count pers.'),
                  selected: selected,
                  onSelected: (_) => setState(() => _guestsCount = count),
                );
              }),
            ),
            const SizedBox(height: 14),
            Text(
              'Date & créneau souhaité',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _datePresets.map((preset) {
                return ActionChip(
                  label: Text(preset),
                  onPressed: () {
                    setState(() => _dateController.text = preset);
                  },
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('booking_date_field'),
              controller: _dateController,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Date de réservation',
                hintText: 'Ex : Samedi • 17h30',
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AkwabaColors.warm,
                borderRadius: BorderRadius.circular(AkwabaRadii.md),
                border: Border.all(color: AkwabaColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Total ($_guestsCount pers.)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AkwabaColors.inkSoft,
                      ),
                    ),
                  ),
                  Text(
                    FrenchFormatters.formatXof(totalXof),
                    key: const Key('booking_draft_total_text'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AkwabaColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Annuler'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    key: const Key('booking_continue_geniuspay_button'),
                    onPressed: () {
                      final trimmedDate = _dateController.text.trim();
                      Navigator.of(context).pop(
                        DateBookingDraft(
                          guestsCount: _guestsCount.clamp(1, 6),
                          bookingDate:
                              trimmedDate.isEmpty ? 'Ce week-end' : trimmedDate,
                        ),
                      );
                    },
                    child: const Text('Continuer vers GeniusPay'),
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
