import 'package:flutter/material.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../../auth/data/auth_models.dart';
import '../../../profile/presentation/widgets/profile_edit_form.dart';
import '../../data/discover_models.dart';

Future<DiscoverFilters?> showDiscoverFiltersSheet(
  BuildContext context, {
  required DiscoverFilters initialFilters,
  required AppMeta meta,
}) {
  return showModalBottomSheet<DiscoverFilters>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AkwabaColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AkwabaRadii.lg)),
    ),
    builder: (sheetContext) => _DiscoverFiltersSheet(
      initialFilters: initialFilters,
      meta: meta,
    ),
  );
}

class _DiscoverFiltersSheet extends StatefulWidget {
  const _DiscoverFiltersSheet({
    required this.initialFilters,
    required this.meta,
  });

  final DiscoverFilters initialFilters;
  final AppMeta meta;

  @override
  State<_DiscoverFiltersSheet> createState() => _DiscoverFiltersSheetState();
}

class _DiscoverFiltersSheetState extends State<_DiscoverFiltersSheet> {
  late String _commune;
  late String _intention;
  late bool _verifiedOnly;
  late bool _diasporaOnly;
  late bool _onlineOnly;

  @override
  void initState() {
    super.initState();
    _commune = widget.initialFilters.commune;
    _intention = widget.initialFilters.intention;
    _verifiedOnly = widget.initialFilters.verifiedOnly;
    _diasporaOnly = widget.initialFilters.diasporaOnly;
    _onlineOnly = widget.initialFilters.onlineOnly;
  }

  List<String> _buildCommuneOptions() {
    final seen = <String>{'all'};
    final list = <String>[];
    void addAll(Iterable<String> items) {
      for (final item in items) {
        if (item == 'Abidjan') {
          continue;
        }
        if (seen.add(item)) {
          list.add(item);
        }
      }
    }

    addAll(widget.meta.communes);
    addAll(widget.meta.cities);
    addAll(widget.meta.diasporaHubs);
    if (_commune != 'all' && seen.add(_commune)) {
      list.insert(0, _commune);
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final communeOptions = _buildCommuneOptions();
    final intentionOptions = <String>[
      ...ProfileEditForm.intentions,
      if (_intention != 'all' && !ProfileEditForm.intentions.contains(_intention))
        _intention,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Filtres 225 & Diaspora',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  key: const Key('filters_sheet_reset_button'),
                  onPressed: () {
                    Navigator.of(context).pop(
                      const DiscoverFilters.initial(includeSwiped: true),
                    );
                  },
                  child: const Text('Tout voir'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('filter_commune_dropdown'),
              initialValue: _commune,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Commune / Ville / Diaspora',
              ),
              items: <DropdownMenuItem<String>>[
                const DropdownMenuItem<String>(
                  value: 'all',
                  child: Text('Toute la CI & Diaspora'),
                ),
                ...communeOptions.map(
                  (c) => DropdownMenuItem<String>(
                    value: c,
                    child: Text(c, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _commune = value);
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('filter_intention_dropdown'),
              initialValue: _intention,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Intention',
              ),
              items: <DropdownMenuItem<String>>[
                const DropdownMenuItem<String>(
                  value: 'all',
                  child: Text('Toutes les intentions'),
                ),
                ...intentionOptions.map(
                  (item) => DropdownMenuItem<String>(
                    value: item,
                    child: Text(item, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _intention = value);
                }
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('filter_verified_switch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Uniquement profils Vérifiés 225'),
              value: _verifiedOnly,
              onChanged: (v) => setState(() => _verifiedOnly = v),
            ),
            SwitchListTile(
              key: const Key('filter_diaspora_switch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Diaspora & Passeport Babi'),
              value: _diasporaOnly,
              onChanged: (v) => setState(() => _diasporaOnly = v),
            ),
            SwitchListTile(
              key: const Key('filter_online_switch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Actifs maintenant'),
              value: _onlineOnly,
              onChanged: (v) => setState(() => _onlineOnly = v),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('filters_apply_button'),
              onPressed: () {
                Navigator.of(context).pop(
                  DiscoverFilters(
                    commune: _commune,
                    intention: _intention,
                    verifiedOnly: _verifiedOnly,
                    diasporaOnly: _diasporaOnly,
                    onlineOnly: _onlineOnly,
                    includeSwiped: false,
                  ),
                );
              },
              child: const Text('Appliquer les filtres'),
            ),
          ],
        ),
      ),
    );
  }
}
