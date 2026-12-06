import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../../../core/widgets/trust_badge.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../chat/data/chat_models.dart';
import '../../../chat/presentation/widgets/direct_message_dialog.dart';
import '../../../payments/application/payment_orchestrator.dart';
import '../../../payments/application/wallet_controller.dart';
import '../../../payments/data/payment_models.dart';
import '../../../payments/data/wallet_repository.dart';
import '../../../payments/presentation/widgets/geniuspay_checkout_sheet.dart';
import '../../application/dates_controller.dart';
import '../../data/dates_models.dart';
import '../widgets/date_booking_details_sheet.dart';

class DatesTabScreen extends ConsumerStatefulWidget {
  const DatesTabScreen({
    super.key,
    this.onInsufficientCauris,
    this.onOpenChat,
  });

  final VoidCallback? onInsufficientCauris;
  final void Function(String matchId)? onOpenChat;

  @override
  ConsumerState<DatesTabScreen> createState() => _DatesTabScreenState();
}

class _DatesTabScreenState extends ConsumerState<DatesTabScreen> {
  static const List<PaymentMethodInfo> _fallbackMethods = <PaymentMethodInfo>[
    PaymentMethodInfo(
      code: 'wave',
      label: 'Wave Côte d\'Ivoire',
      badge: 'Instantané',
      operatorFeePct: 0.01,
      geniusFeePct: 0.015,
      geniusFixedXof: 0,
      countries: <String>['CI'],
    ),
    PaymentMethodInfo(
      code: 'orange_money',
      label: 'Orange Money',
      badge: 'CI',
      operatorFeePct: 0.015,
      geniusFeePct: 0.015,
      geniusFixedXof: 50,
      countries: <String>['CI'],
    ),
    PaymentMethodInfo(
      code: 'mtn_momo',
      label: 'MTN MoMo',
      badge: 'CI',
      operatorFeePct: 0.015,
      geniusFeePct: 0.015,
      geniusFixedXof: 50,
      countries: <String>['CI'],
    ),
    PaymentMethodInfo(
      code: 'card',
      label: 'Carte Bancaire (Visa / Mastercard)',
      badge: 'International',
      operatorFeePct: 0.025,
      geniusFeePct: 0.015,
      geniusFixedXof: 100,
      countries: <String>['CI', 'FR'],
    ),
  ];

  bool _tonightAvailable = false;
  String _selectedMood = CeSoirMoodOption.defaults.first.value;
  bool? _lastSyncedAvailable;
  String? _lastSyncedMood;

  void _syncMoodFromUser(bool userAvailable, String userMoodRaw) {
    final normalizedMood = normalizeMoodForSelection(userMoodRaw);
    if (_lastSyncedAvailable == null ||
        _lastSyncedAvailable != userAvailable) {
      _tonightAvailable = userAvailable;
      _lastSyncedAvailable = userAvailable;
    }
    if (_lastSyncedMood == null || _lastSyncedMood != normalizedMood) {
      _selectedMood = normalizedMood;
      _lastSyncedMood = normalizedMood;
    }
  }

  Future<void> _saveMood({
    required bool available,
    required String mood,
  }) async {
    setState(() {
      _tonightAvailable = available;
      _selectedMood = mood;
    });
    final ok = await ref
        .read(datesControllerProvider.notifier)
        .updateTonightMood(available: available, mood: mood);
    if (!mounted) {
      return;
    }
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Envie du soir mise à jour !')),
      );
    } else {
      final err = ref.read(datesControllerProvider).errorMessage;
      if (err != null && err.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    }
  }

  Future<List<PaymentMethodInfo>> _resolvePaymentMethods() async {
    final cached = ref.read(walletControllerProvider).catalog?.paymentMethods;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    try {
      final catalog = await ref.read(walletRepositoryProvider).getCatalog();
      if (catalog.paymentMethods.isNotEmpty) {
        return catalog.paymentMethods;
      }
    } catch (_) {
      // Fallback to standard CI GeniusPay methods if catalog fetch fails.
    }
    return _fallbackMethods;
  }

  Future<void> _startBooking(SafeDateSpot spot) async {
    final draft = await showDateBookingDetailsSheet(context, spot: spot);
    if (!mounted || draft == null) {
      return;
    }

    final methods = await _resolvePaymentMethods();
    if (!mounted) {
      return;
    }

    final user = ref.read(authControllerProvider).user;
    final selectedMethodCode =
        ref.read(walletControllerProvider).selectedMethodCode;
    final totalXof = spot.ticketPriceXof * draft.guestsCount;

    final session = await showModalBottomSheet<CheckoutSession>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => GeniusPayPreCheckoutSheet(
        itemCode: spot.id,
        itemTitle: 'Safe Date • ${spot.name} (${draft.guestsCount} pers.)',
        amountXof: totalXof,
        paymentMethods: methods,
        initialMethodCode: selectedMethodCode,
        initialPhone: user?.phone ?? '',
        onCreateSession: (methodCode, phone) {
          return ref
              .read(datesControllerProvider.notifier)
              .createBookingSession(
                spot: spot,
                bookingDate: draft.bookingDate,
                guestsCount: draft.guestsCount,
                paymentMethod: methodCode,
                customerPhone: phone,
              );
        },
      ),
    );

    if (!mounted || session == null) {
      return;
    }

    final outcome =
        await ref.read(paymentOrchestratorProvider).openCheckoutAndPoll(
              context: context,
              session: session,
              itemTitle: session.itemTitle,
              paymentMethod: session.paymentMethod ?? selectedMethodCode,
            );
    if (!mounted) {
      return;
    }

    await ref.read(datesControllerProvider.notifier).refreshSpotsOnly();
    if (!mounted) {
      return;
    }

    if (outcome.isCompleted) {
      final suffix = outcome.grantedSummary.trim().isNotEmpty
          ? ' ${outcome.grantedSummary.trim()}'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Réservation Safe Date confirmée !$suffix'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(datesControllerProvider);
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final appConfig = ref.watch(appConfigProvider);

    if (user != null) {
      _syncMoodFromUser(user.tonightAvailable, user.tonightMood);
    }

    final textTheme = Theme.of(context).textTheme;

    return RefreshIndicator(
      color: AkwabaColors.terracotta,
      onRefresh: () => ref.read(datesControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: <Widget>[
          Text(
            'Ce Soir à Babi & Safe Dates',
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Passez de la discussion à une rencontre réelle dans des lieux publics vérifiés et chaleureux.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),

          // Section 1: Ce Soir Mood & Radar (#35)
          Card(
            key: const Key('ce_soir_mood_card'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Mon envie du soir :',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.ink,
                    ),
                  ),
                  SwitchListTile(
                    key: const Key('ce_soir_available_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Disponible ce soir',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Apparaître dans le radar des sorties ce soir à Abidjan & Diaspora.',
                    ),
                    value: _tonightAvailable,
                    onChanged: state.isUpdatingMood
                        ? null
                        : (val) => _saveMood(
                              available: val,
                              mood: _selectedMood,
                            ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('ce_soir_mood_$_selectedMood'),
                    initialValue: _selectedMood,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Programme souhaité ce soir',
                    ),
                    items: CeSoirMoodOption.defaults.map((opt) {
                      return DropdownMenuItem<String>(
                        value: opt.value,
                        child: Text(
                          opt.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(growable: false),
                    onChanged: state.isUpdatingMood
                        ? null
                        : (value) {
                            if (value != null) {
                              _saveMood(available: true, mood: value);
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Membres disponibles ce soir',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (state.isLoading && state.tonightMembers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: CircularProgressIndicator(
                  color: AkwabaColors.terracotta,
                ),
              ),
            )
          else if (state.tonightMembers.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Aucun membre disponible ce soir pour le moment. Activez votre envie du soir !',
                ),
              ),
            )
          else
            ...state.tonightMembers.map((member) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _TonightMemberCard(
                  member: member,
                  appConfig: appConfig,
                  onTapDm: () {
                    showDirectMessageDialog(
                      context,
                      target: DirectDmTarget(
                        id: member.id,
                        name: member.name,
                        commune: member.commune,
                        avatarUrl: member.avatarUrl,
                        tonightMood: member.cleanMoodLabel,
                      ),
                      initialMessage:
                          'Salut ${member.name} ! Ton programme "${member.cleanMoodLabel}" me tente bien ce soir !',
                      onInsufficientCauris: widget.onInsufficientCauris,
                      onSentOpenChat: widget.onOpenChat,
                    );
                  },
                ),
              );
            }),

          // Section 2: Mes Réservations & Pass Safe Date (#36) — hidden if empty
          if (state.myBookings.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              'Mes Réservations & Pass Safe Date',
              key: const Key('my_bookings_heading'),
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            ...state.myBookings.map((booking) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _BookingCard(booking: booking),
              );
            }),
          ],

          // Section 3: Lieux Partenaires Safe Date & Billetterie (#36, #37)
          const SizedBox(height: 16),
          Text(
            'Lieux Partenaires Safe Date & Billetterie Événements (GeniusPay)',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: CommuneFilterOption.defaults.map((opt) {
              final selected = state.selectedCommune == opt.value;
              return ChoiceChip(
                key: Key('dates_commune_chip_${opt.value}'),
                label: Text(opt.label),
                selected: selected,
                onSelected: (_) => ref
                    .read(datesControllerProvider.notifier)
                    .filterByCommune(opt.value),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 12),
          if (state.isLoading && state.spots.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: CircularProgressIndicator(
                  color: AkwabaColors.terracotta,
                ),
              ),
            )
          else if (state.errorMessage != null && state.spots.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    Text(state.errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () =>
                          ref.read(datesControllerProvider.notifier).loadAll(),
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              ),
            )
          else if (state.spots.isEmpty)
            Card(
              key: const Key('dates_spots_empty_card'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    const Text(
                      'Aucun lieu Safe Date trouvé pour cette commune.',
                      textAlign: TextAlign.center,
                    ),
                    if (state.selectedCommune != 'all') ...<Widget>[
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: () => ref
                            .read(datesControllerProvider.notifier)
                            .filterByCommune('all'),
                        child: const Text('Voir toutes les communes'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            ...state.spots.map((spot) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SafeDateSpotCard(
                  spot: spot,
                  appConfig: appConfig,
                  onBook: () => _startBooking(spot),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _TonightMemberCard extends StatelessWidget {
  const _TonightMemberCard({
    required this.member,
    required this.appConfig,
    required this.onTapDm,
  });

  final TonightMember member;
  final AppConfig appConfig;
  final VoidCallback onTapDm;

  @override
  Widget build(BuildContext context) {
    final resolvedAvatar = appConfig.resolveMediaUrl(member.avatarUrl);

    return Card(
      key: Key('tonight_member_card_${member.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AkwabaColors.terracottaSoft,
                  backgroundImage: resolvedAvatar != null
                      ? CachedNetworkImageProvider(resolvedAvatar)
                      : null,
                  child: resolvedAvatar == null
                      ? Text(
                          member.name.isNotEmpty
                              ? member.name.substring(0, 1).toUpperCase()
                              : 'A',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AkwabaColors.terracottaDeep,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${member.name}, ${member.age}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AkwabaColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        member.commune.isNotEmpty
                            ? member.commune
                            : member.city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AkwabaColors.inkSoft,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          if (member.compatibilityScore > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AkwabaColors.terracottaSoft,
                                borderRadius:
                                    BorderRadius.circular(AkwabaRadii.pill),
                              ),
                              child: Text(
                                '${member.compatibilityScore}% alchimie',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AkwabaColors.terracottaDeep,
                                ),
                              ),
                            ),
                          TrustBadge(
                            verified225: member.verified225,
                            trustScore: member.trustScore,
                            onlineStatus: member.onlineStatus,
                          ),
                          if (member.onlineStatus)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AkwabaColors.lagoonSoft,
                                borderRadius:
                                    BorderRadius.circular(AkwabaRadii.pill),
                              ),
                              child: const Text(
                                'En ligne',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AkwabaColors.lagoon,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AkwabaColors.warm,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
              ),
              child: Text(
                member.cleanMoodLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AkwabaColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: Key('tonight_dm_${member.id}'),
              onPressed: onTapDm,
              icon: const Icon(Icons.send_rounded, size: 17),
              label: const Text('Proposer une sortie (DM Direct)'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking});

  final DateBooking booking;

  @override
  Widget build(BuildContext context) {
    final confirmed = booking.isConfirmed;
    return Card(
      key: Key('date_booking_${booking.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    booking.spotName.isNotEmpty
                        ? booking.spotName
                        : 'Pass Safe Date',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  key: Key('booking_status_${booking.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color:
                        confirmed ? AkwabaColors.lagoonSoft : AkwabaColors.goldSoft,
                    borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                  ),
                  child: Text(
                    confirmed ? 'Confirmé ✓' : 'En attente',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: confirmed ? AkwabaColors.lagoon : AkwabaColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${booking.spotCommune} • ${booking.bookingDate} (${booking.guestsCount} pers.)',
              style: const TextStyle(
                fontSize: 13,
                color: AkwabaColors.inkSoft,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    booking.paymentReference,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AkwabaColors.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  FrenchFormatters.formatXof(booking.totalXof),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AkwabaColors.ink,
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

class _SafeDateSpotCard extends StatelessWidget {
  const _SafeDateSpotCard({
    required this.spot,
    required this.appConfig,
    required this.onBook,
  });

  final SafeDateSpot spot;
  final AppConfig appConfig;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final resolvedImage = appConfig.resolveMediaUrl(spot.imageUrl);
    final defaultTwoGuestsTotal = spot.ticketPriceXof * 2;

    return Card(
      key: Key('safe_date_spot_${spot.id}'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (resolvedImage != null)
            SizedBox(
              height: 150,
              child: CachedNetworkImage(
                imageUrl: resolvedImage,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  color: AkwabaColors.warm,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.restaurant_menu_rounded,
                    size: 36,
                    color: AkwabaColors.terracotta,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    if (spot.commune.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AkwabaColors.warm,
                          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                        ),
                        child: Text(
                          spot.commune,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AkwabaColors.inkSoft,
                          ),
                        ),
                      ),
                    if (spot.category.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AkwabaColors.terracottaSoft,
                          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                        ),
                        child: Text(
                          spot.category,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AkwabaColors.terracottaDeep,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  spot.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AkwabaColors.ink,
                  ),
                ),
                if (spot.vibe.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    spot.vibe,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AkwabaColors.inkSoft,
                    ),
                  ),
                ],
                if (spot.perkAkwaba.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AkwabaColors.lagoonSoft,
                      borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                    ),
                    child: Text(
                      spot.perkAkwaba,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AkwabaColors.lagoon,
                      ),
                    ),
                  ),
                ],
                if (spot.nextEventTitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    'Prochain événement : ${spot.nextEventTitle} (${spot.nextEventDate})',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AkwabaColors.ink,
                    ),
                  ),
                ],
                if (spot.budgetXof.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    'Budget lieu : ${spot.budgetXof}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AkwabaColors.inkMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  key: Key('book_spot_${spot.id}'),
                  onPressed: onBook,
                  child: Text(
                    'Réserver billet Safe Date (${FrenchFormatters.formatXof(defaultTwoGuestsTotal)} / 2 pers.)',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
