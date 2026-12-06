import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../auth/data/auth_models.dart';
import '../../application/profile_controller.dart';
import '../../data/profile_models.dart';

class PassportBabiCard extends ConsumerStatefulWidget {
  const PassportBabiCard({super.key});

  static const List<String> destinationCities = <String>[
    '',
    'Abidjan',
    'Grand-Bassam',
    'Assinie',
    'Yamoussoukro',
    'Paris',
    'Montréal',
  ];

  @override
  ConsumerState<PassportBabiCard> createState() => _PassportBabiCardState();
}

class _PassportBabiCardState extends ConsumerState<PassportBabiCard> {
  late String _targetCity;
  late final TextEditingController _arrivalController;
  late final TextEditingController _departureController;
  String? _syncedUserId;
  bool _lastSyncedPassportActive = false;
  String _lastSyncedCity = '';
  String _lastSyncedArrival = '';
  String _lastSyncedDeparture = '';

  @override
  void initState() {
    super.initState();
    _targetCity = '';
    _arrivalController = TextEditingController();
    _departureController = TextEditingController();
  }

  @override
  void dispose() {
    _arrivalController.dispose();
    _departureController.dispose();
    super.dispose();
  }

  void _syncFromUserIfNeeded(UserSelf user) {
    final serverCity = user.passportActive &&
            PassportBabiCard.destinationCities.contains(user.passportTargetCity)
        ? user.passportTargetCity
        : '';
    final serverArrival = user.passportArrivalDate;
    final serverDeparture = user.passportDepartureDate;

    if (_syncedUserId != user.id) {
      _syncedUserId = user.id;
      _lastSyncedPassportActive = user.passportActive;
      _lastSyncedCity = serverCity;
      _lastSyncedArrival = serverArrival;
      _lastSyncedDeparture = serverDeparture;
      _targetCity = serverCity;
      _arrivalController.text = serverArrival;
      _departureController.text = serverDeparture;
      return;
    }

    if (user.passportActive != _lastSyncedPassportActive ||
        serverCity != _lastSyncedCity) {
      if (_targetCity == _lastSyncedCity) {
        _targetCity = serverCity;
      }
      _lastSyncedPassportActive = user.passportActive;
      _lastSyncedCity = serverCity;
    }
    if (serverArrival != _lastSyncedArrival) {
      if (_arrivalController.text == _lastSyncedArrival) {
        _arrivalController.text = serverArrival;
      }
      _lastSyncedArrival = serverArrival;
    }
    if (serverDeparture != _lastSyncedDeparture) {
      if (_departureController.text == _lastSyncedDeparture) {
        _departureController.text = serverDeparture;
      }
      _lastSyncedDeparture = serverDeparture;
    }
  }

  Future<void> _savePassport() async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) {
      return;
    }

    final active = _targetCity.isNotEmpty;
    final needsPaymentWarning = active &&
        !user.passportActive &&
        user.subscriptionTier != 'diaspora_vip';

    if (needsPaymentWarning) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirmation Passeport Babi'),
          content: Text(
            'L’activation du Passeport Babi vers $_targetCity coûte 200 Cauris (gratuit avec Pass Diaspora VIP). Continuer ?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              key: const Key('passport_confirm_cost_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Activer (200 Cauris)'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) {
        return;
      }
    }

    try {
      await ref.read(profileControllerProvider.notifier).updatePassport(
            PassportUpdateRequest(
              active: active,
              targetCity: _targetCity,
              arrivalDate: _arrivalController.text.trim(),
              departureDate: _departureController.text.trim(),
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              active
                  ? 'Passeport Babi activé pour $_targetCity !'
                  : 'Passeport Babi désactivé.',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted && !e.isInsufficientCauris) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final isBusy =
        ref.watch(profileControllerProvider.select((s) => s.isUpdatingPassport));
    if (user == null) {
      return const SizedBox.shrink();
    }

    _syncFromUserIfNeeded(user);

    final isFreeUpdate =
        user.passportActive || user.subscriptionTier == 'diaspora_vip';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.flight_takeoff_rounded, color: AkwabaColors.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Passeport Babi (Voyage / Retour au pays)',
                    style: Theme.of(context).textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              user.passportActive
                  ? 'Passeport actif (${user.passportTargetCity}) — modification de ville ou dates gratuite.'
                  : (isFreeUpdate
                      ? 'Inclus gratuitement avec votre Pass Diaspora VIP.'
                      : 'Activation : 200 Cauris (gratuit avec Pass Diaspora VIP).'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: user.passportActive
                    ? AkwabaColors.lagoon
                    : AkwabaColors.inkSoft,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('passport_city_dropdown'),
              initialValue: _targetCity,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Ville de destination',
              ),
              items: PassportBabiCard.destinationCities.map((city) {
                return DropdownMenuItem<String>(
                  value: city,
                  child: Text(
                    city.isEmpty ? 'Aucun voyage prévu' : city,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(growable: false),
              onChanged: isBusy
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _targetCity = value);
                      }
                    },
            ),
            if (_targetCity.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('passport_arrival_field'),
                      controller: _arrivalController,
                      enabled: !isBusy,
                      decoration: const InputDecoration(
                        labelText: "Date d'arrivée",
                        hintText: 'AAAA-MM-JJ',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      key: const Key('passport_departure_field'),
                      controller: _departureController,
                      enabled: !isBusy,
                      decoration: const InputDecoration(
                        labelText: 'Date de retour',
                        hintText: 'AAAA-MM-JJ',
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('passport_save_button'),
              onPressed: isBusy ? null : _savePassport,
              icon: isBusy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.public_rounded, size: 18),
              label: Text(
                _targetCity.isEmpty
                    ? 'Désactiver Passeport Babi'
                    : (user.passportActive
                        ? 'Mettre à jour Passeport Babi'
                        : 'Activer Passeport Babi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
