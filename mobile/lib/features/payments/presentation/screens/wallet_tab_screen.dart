import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../auth/data/auth_models.dart';
import '../../application/payment_orchestrator.dart';
import '../../application/wallet_controller.dart';
import '../../data/payment_models.dart';
import '../widgets/geniuspay_checkout_sheet.dart';
import '../widgets/iap_readiness_card.dart';

class WalletTabScreen extends ConsumerStatefulWidget {
  const WalletTabScreen({super.key});

  @override
  ConsumerState<WalletTabScreen> createState() => _WalletTabScreenState();
}

class _WalletTabScreenState extends ConsumerState<WalletTabScreen> {
  int _historyTabIndex = 0;
  final Set<String> _announcedPaymentReferences = <String>{};

  static const List<int> _streakRewards = <int>[15, 20, 25, 30, 35, 40];

  void _showPaymentCompletedSnackBar({
    required String reference,
    required String summary,
  }) {
    if (!mounted) {
      return;
    }
    if (reference.isNotEmpty && !_announcedPaymentReferences.add(reference)) {
      return;
    }
    final cleanSummary = summary.trim();
    final suffix = cleanSummary.isNotEmpty ? ' $cleanSummary' : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Paiement GeniusPay validé !$suffix'),
      ),
    );
  }

  Future<void> _handleDailyCheckin() async {
    final result =
        await ref.read(walletControllerProvider.notifier).claimDailyCheckin();
    if (!mounted || result == null) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.message.isNotEmpty
              ? result.message
              : (result.alreadyClaimed
                  ? 'Bonus du jour déjà réclamé ! Reviens demain.'
                  : '+${result.reward} Cauris offerts !'),
        ),
      ),
    );
  }

  Future<void> _openCheckoutFlow({
    required String itemCode,
    required String itemTitle,
    required int amountXof,
  }) async {
    final walletState = ref.read(walletControllerProvider);
    final catalog = walletState.catalog;
    final authUser = ref.read(authControllerProvider).user;
    if (catalog == null) {
      return;
    }

    final orchestrator = ref.read(paymentOrchestratorProvider);
    final walletRepo = ref.read(walletControllerProvider.notifier);

    final session = await showModalBottomSheet<CheckoutSession>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return GeniusPayPreCheckoutSheet(
          itemCode: itemCode,
          itemTitle: itemTitle,
          amountXof: amountXof,
          paymentMethods: catalog.paymentMethods,
          initialMethodCode: walletState.selectedMethodCode,
          initialPhone: authUser?.phone ?? '+2250708112233',
          onCreateSession: (methodCode, phone) async {
            walletRepo.selectPaymentMethod(methodCode);
            return orchestrator.createStoreCheckoutSession(
              itemCode: itemCode,
              itemTitle: itemTitle,
              paymentMethod: methodCode,
              customerPhone: phone,
            );
          },
        );
      },
    );

    if (session == null || !mounted) {
      return;
    }

    final outcome = await orchestrator.openCheckoutAndPoll(
      context: context,
      session: session,
      itemTitle: itemTitle,
      paymentMethod: session.paymentMethod ?? walletState.selectedMethodCode,
    );
    if (!mounted) {
      return;
    }
    if (outcome.isCompleted) {
      _showPaymentCompletedSnackBar(
        reference: outcome.reference,
        summary: outcome.grantedSummary,
      );
    } else if (outcome.status == CheckoutOutcomeStatus.failed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            outcome.errorMessage ?? 'Paiement GeniusPay non validé.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletControllerProvider);
    final authUser = ref.watch(authControllerProvider.select((s) => s.user));
    final activeUser = walletState.wallet?.user ?? authUser;
    final catalog = walletState.catalog;

    ref.listen<String?>(
      walletControllerProvider.select((s) => s.lastCompletedReference),
      (previous, next) {
        if (next != null && next.isNotEmpty && next != previous && mounted) {
          final summary =
              ref.read(walletControllerProvider).lastGrantedSummary ?? '';
          _showPaymentCompletedSnackBar(
            reference: next,
            summary: summary,
          );
        }
      },
    );

    if (walletState.isLoading && catalog == null && walletState.wallet == null) {
      return const Center(
        child: CircularProgressIndicator(color: AkwabaColors.terracotta),
      );
    }

    if (walletState.errorMessage != null && catalog == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.wifi_off_rounded,
                    color: AkwabaColors.danger,
                    size: 32,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    walletState.errorMessage!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () =>
                        ref.read(walletControllerProvider.notifier).loadAll(),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final transactions =
        walletState.wallet?.transactions ?? const <WalletTransaction>[];
    final orders = walletState.wallet?.orders ?? const <PaymentOrder>[];

    return RefreshIndicator(
      color: AkwabaColors.terracotta,
      onRefresh: () => ref.read(walletControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: <Widget>[
          _WalletHeroCard(user: activeUser),
          const SizedBox(height: 14),
          _DailyCheckinCard(
            streak: activeUser?.checkinStreak ?? 0,
            isCheckingIn: walletState.isCheckingIn,
            alreadyClaimedToday: walletState.alreadyClaimedToday,
            checkinNotice: walletState.checkinNotice,
            checkinSuccess: walletState.checkinSuccess,
            streakRewards: _streakRewards,
            onClaim: _handleDailyCheckin,
          ),
          if (walletState.errorMessage != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AkwabaColors.dangerBg,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                border: Border.all(color: AkwabaColors.dangerBorder),
              ),
              child: Text(
                walletState.errorMessage!,
                style: const TextStyle(
                  color: AkwabaColors.dangerDark,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
          if (catalog != null) ...<Widget>[
            const SizedBox(height: 20),
            const _SectionHeader(
              title: 'Pass Flexibles en FCFA (XOF) — Via GeniusPay',
              subtitle:
                  'Passeport Babi, Super Likes et visibilité multipliée à Abidjan.',
            ),
            const SizedBox(height: 10),
            ...catalog.subscriptions.map(
              (plan) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SubscriptionPlanCard(
                  plan: plan,
                  onBuy: () => _openCheckoutFlow(
                    itemCode: plan.code,
                    itemTitle: plan.name,
                    amountXof: plan.priceXof,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const _SectionHeader(
              title: "Packs de Cauris à l'acte (Sans abonnement)",
              subtitle:
                  'Rechargez uniquement selon vos besoins, sans renouvellement automatique.',
            ),
            const SizedBox(height: 10),
            ...catalog.caurisPacks.map(
              (pack) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CaurisPackCard(
                  pack: pack,
                  onBuy: () => _openCheckoutFlow(
                    itemCode: pack.code,
                    itemTitle: pack.name,
                    amountXof: pack.priceXof,
                  ),
                ),
              ),
            ),
            if (catalog.caurisActions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              const _SectionHeader(
                title: 'Tarifs des actions en Cauris',
                subtitle: 'Utilisation transparente à la carte dans AKWABA.',
              ),
              const SizedBox(height: 8),
              _CaurisActionsTable(
                actions: catalog.caurisActions,
                gifts: catalog.culturalGifts,
              ),
            ],
            const SizedBox(height: 16),
            IapReadinessCard(
              capabilities: walletState.iapCapabilities,
              products: walletState.iapProducts,
              arbitrationNote: catalog.storeArbitrationNote,
              isLoading: walletState.isLoadingIap,
              isPurchasing: walletState.isPurchasingIap,
              statusMessage: walletState.iapStatusMessage,
              onRestorePurchases: () => ref
                  .read(walletControllerProvider.notifier)
                  .restoreStorePurchases(),
              onPurchaseSku: (sku) => ref
                  .read(walletControllerProvider.notifier)
                  .purchaseViaStore(sku),
            ),
          ],
          const SizedBox(height: 20),
          _HistorySection(
            selectedIndex: _historyTabIndex,
            transactions: transactions,
            orders: orders,
            onTabChanged: (index) => setState(() => _historyTabIndex = index),
          ),
        ],
      ),
    );
  }
}

class _WalletHeroCard extends StatelessWidget {
  const _WalletHeroCard({required this.user});

  final UserSelf? user;

  @override
  Widget build(BuildContext context) {
    final balance = user?.caurisBalance ?? 0;
    final tier = user?.subscriptionTier ?? 'free';
    final isFree = tier.toLowerCase() == 'free' || tier.trim().isEmpty;
    final expiryFr = FrenchFormatters.formatDateFr(user?.subscriptionExpiresAt);

    final subscriptionText = isFree
        ? 'Compte Gratuit — Les discussions après match sont déjà illimitées.'
        : (expiryFr.isNotEmpty
            ? 'Pass actif : ${tier.toUpperCase()} (Expire le $expiryFr)'
            : 'Pass actif : ${tier.toUpperCase()}');

    return Container(
      key: const Key('wallet_hero_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF1F1510), Color(0xFF3A2419)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AkwabaRadii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.toll_rounded, color: AkwabaColors.gold, size: 18),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Portefeuille AKWABA',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFFF3D599),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                if (user?.passportActive == true &&
                    user!.passportTargetCity.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                    ),
                    child: Text(
                      'Passeport • ${user!.passportTargetCity}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$balance Cauris disponibles',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x1FFFFFFF),
              borderRadius: BorderRadius.circular(AkwabaRadii.sm),
            ),
            child: Text(
              subscriptionText,
              style: TextStyle(
                color: isFree
                    ? const Color(0xFFF6EFE6)
                    : const Color(0xFFFBE2A6),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyCheckinCard extends StatelessWidget {
  const _DailyCheckinCard({
    required this.streak,
    required this.isCheckingIn,
    required this.alreadyClaimedToday,
    required this.checkinNotice,
    required this.checkinSuccess,
    required this.streakRewards,
    required this.onClaim,
  });

  final int streak;
  final bool isCheckingIn;
  final bool alreadyClaimedToday;
  final String? checkinNotice;
  final bool checkinSuccess;
  final List<int> streakRewards;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('daily_checkin_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: AkwabaColors.terracotta,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Bonus de connexion quotidien',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AkwabaColors.goldSoft,
                    borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                    border: Border.all(color: AkwabaColors.border),
                  ),
                  child: Text(
                    'Série actuelle : $streak ${streak > 1 ? 'jours' : 'jour'}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List<Widget>.generate(streakRewards.length, (index) {
                final dayNumber = index + 1;
                final reward = streakRewards[index];
                final reached = streak >= dayNumber;
                final label = dayNumber == 6 ? 'Jour 6+' : 'Jour $dayNumber';
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: reached
                        ? AkwabaColors.terracottaSoft
                        : AkwabaColors.surfaceTinted,
                    borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                    border: Border.all(
                      color: reached
                          ? AkwabaColors.terracotta
                          : AkwabaColors.border,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: reached
                              ? AkwabaColors.terracottaDeep
                              : AkwabaColors.inkMuted,
                        ),
                      ),
                      Text(
                        '+$reward',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: reached
                              ? AkwabaColors.terracottaDeep
                              : AkwabaColors.ink,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
            if (checkinNotice != null && checkinNotice!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                key: const Key('daily_checkin_notice'),
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: checkinSuccess
                      ? AkwabaColors.lagoonSoft
                      : AkwabaColors.goldSoft,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(
                    color: checkinSuccess
                        ? AkwabaColors.lagoon
                        : AkwabaColors.borderStrong,
                  ),
                ),
                child: Text(
                  checkinNotice!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: checkinSuccess
                        ? AkwabaColors.lagoon
                        : AkwabaColors.ink,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('daily_checkin_button'),
                onPressed: isCheckingIn ? null : onClaim,
                icon: isCheckingIn
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        alreadyClaimedToday
                            ? Icons.check_circle_outline
                            : Icons.card_giftcard_rounded,
                        size: 18,
                      ),
                label: const Text(
                  'Réclamer le bonus du jour (+15 à +40 Cauris)',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 2),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _SubscriptionPlanCard extends StatelessWidget {
  const _SubscriptionPlanCard({required this.plan, required this.onBuy});

  final SubscriptionPlan plan;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AkwabaRadii.md),
        side: BorderSide(
          color: plan.popular ? AkwabaColors.terracotta : AkwabaColors.border,
          width: plan.popular ? 1.6 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: plan.popular
                          ? AkwabaColors.terracottaSoft
                          : AkwabaColors.warm,
                      borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                    ),
                    child: Text(
                      plan.popular ? 'Le plus choisi en CI' : 'Pass Flexible',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: plan.popular
                            ? AkwabaColors.terracottaDeep
                            : AkwabaColors.inkSoft,
                      ),
                    ),
                  ),
                  Text(
                    '+${plan.caurisBonus} Cauris',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.gold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Expanded(
                  child: Text(
                    plan.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  FrenchFormatters.formatXof(plan.priceXof),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AkwabaColors.terracottaDeep,
                  ),
                ),
              ],
            ),
            if (plan.tagline.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(plan.tagline, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 10),
            ...plan.perks.map(
              (perk) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 15,
                        color: AkwabaColors.lagoon,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        perk,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 13,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: Key('buy_plan_${plan.code}'),
                onPressed: onBuy,
                child: const Text('Payer via GeniusPay'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaurisPackCard extends StatelessWidget {
  const _CaurisPackCard({required this.pack, required this.onBuy});

  final CaurisPack pack;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AkwabaColors.goldSoft,
                    borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  ),
                  child: const Icon(
                    Icons.toll_rounded,
                    color: AkwabaColors.gold,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            pack.name,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          if (pack.popular)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AkwabaColors.terracottaSoft,
                                borderRadius:
                                    BorderRadius.circular(AkwabaRadii.pill),
                              ),
                              child: const Text(
                                'Populaire',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AkwabaColors.terracottaDeep,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${pack.caurisAmount} Cauris • ${FrenchFormatters.formatXof(pack.priceXof)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AkwabaColors.terracottaDeep,
                        ),
                      ),
                      if (pack.tagline.isNotEmpty)
                        Text(
                          pack.tagline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              key: Key('buy_pack_${pack.code}'),
              onPressed: onBuy,
              child: const Text('Acheter via GeniusPay'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaurisActionsTable extends StatelessWidget {
  const _CaurisActionsTable({required this.actions, required this.gifts});

  final List<CaurisActionPrice> actions;
  final List<CulturalGiftItem> gifts;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ...actions.map(
              (action) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        action.label,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AkwabaColors.ink,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${action.costCauris} Cauris',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AkwabaColors.gold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (gifts.isNotEmpty) ...<Widget>[
              const Divider(height: 18),
              Text(
                'Cadeaux culturels (Salon Privé)',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.inkSoft,
                    ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: gifts
                    .map(
                      (gift) => Chip(
                        backgroundColor: AkwabaColors.warm,
                        side: const BorderSide(color: AkwabaColors.border),
                        label: Text(
                          '${gift.emoji} ${gift.name} (${gift.costCauris} C)',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({
    required this.selectedIndex,
    required this.transactions,
    required this.orders,
    required this.onTabChanged,
  });

  final int selectedIndex;
  final List<WalletTransaction> transactions;
  final List<PaymentOrder> orders;
  final ValueChanged<int> onTabChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              selectedIndex == 0
                  ? 'Journal du Portefeuille Cauris'
                  : 'Historique des commandes GeniusPay',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: ChoiceChip(
                    key: const Key('history_tab_transactions'),
                    label: Text(
                      'Journal Cauris (${transactions.length})',
                      overflow: TextOverflow.ellipsis,
                    ),
                    selected: selectedIndex == 0,
                    onSelected: (_) => onTabChanged(0),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    key: const Key('history_tab_orders'),
                    label: Text(
                      'Commandes (${orders.length})',
                      overflow: TextOverflow.ellipsis,
                    ),
                    selected: selectedIndex == 1,
                    onSelected: (_) => onTabChanged(1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (selectedIndex == 0)
              transactions.isEmpty
                  ? Text(
                      'Aucune opération enregistrée.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  : Column(
                      children: transactions.map((tx) {
                        final dateStr =
                            FrenchFormatters.formatDateFr(tx.createdAt);
                        final timeStr =
                            FrenchFormatters.formatTimeShort(tx.createdAt);
                        final stamp = [
                          if (dateStr.isNotEmpty) dateStr,
                          if (timeStr.isNotEmpty) timeStr,
                        ].join(' • ');
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      tx.reason,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AkwabaColors.ink,
                                        fontSize: 13,
                                      ),
                                    ),
                                    if (stamp.isNotEmpty ||
                                        tx.reference.isNotEmpty)
                                      Text(
                                        [
                                          if (tx.reference.isNotEmpty)
                                            tx.reference,
                                          if (stamp.isNotEmpty) stamp,
                                        ].join(' • '),
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${tx.isCredit ? '+' : '-'}${tx.amountCauris} Cauris',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: tx.isCredit
                                      ? AkwabaColors.lagoon
                                      : AkwabaColors.terracotta,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(growable: false),
                    )
            else if (orders.isEmpty)
              Text(
                'Aucune commande GeniusPay pour le moment.',
                style: Theme.of(context).textTheme.bodyMedium,
              )
            else
              Column(
                children: orders.map((order) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${order.reference} • ${order.displayProductName}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AkwabaColors.ink,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${order.displayMethod} • ${order.status}',
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          FrenchFormatters.formatXof(order.amountXof),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AkwabaColors.ink,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(growable: false),
              ),
          ],
        ),
      ),
    );
  }
}
