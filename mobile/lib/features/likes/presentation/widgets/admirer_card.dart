import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../discover/presentation/widgets/discover_avatar_image.dart';
import '../../data/likes_models.dart';

class AdmirerCard extends StatelessWidget {
  const AdmirerCard({
    super.key,
    required this.admirer,
    required this.appConfig,
    required this.revealCostCauris,
    required this.isBusy,
    required this.onReveal,
    required this.onLikeBack,
    this.onTapUnlockedCard,
  });

  final AdmirerItem admirer;
  final AppConfig appConfig;
  final int revealCostCauris;
  final bool isBusy;
  final VoidCallback onReveal;
  final VoidCallback onLikeBack;
  final VoidCallback? onTapUnlockedCard;

  @override
  Widget build(BuildContext context) {
    final p = admirer.profile;
    final isLocked = !admirer.unlocked || p.blurred;
    final resolvedAvatar = appConfig.resolveMediaUrl(p.avatarUrl);
    final badgeLabel =
        admirer.action == 'super_like' ? 'Super Cœur ★' : 'A aimé ♥';

    return Card(
      key: Key('admirer_card_${p.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: admirer.unlocked ? onTapUnlockedCard : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 170,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  DiscoverAvatarImage(
                    resolvedUrl: resolvedAvatar,
                    name: p.name,
                    blurred: isLocked,
                    blurSigma: 16,
                  ),
                  if (isLocked)
                    const Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xAA1F1510),
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${p.name}, ${p.age}',
                          style: Theme.of(context).textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: admirer.action == 'super_like'
                              ? AkwabaColors.goldSoft
                              : AkwabaColors.terracottaSoft,
                          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: admirer.action == 'super_like'
                                ? AkwabaColors.ink
                                : AkwabaColors.terracottaDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${p.commune} • ${p.intention}',
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  if (admirer.unlocked)
                    FilledButton(
                      key: Key('admirer_like_back_${p.id}'),
                      onPressed: isBusy ? null : onLikeBack,
                      child: Text(
                        isBusy ? 'Validation...' : 'Matcher & discuter',
                      ),
                    )
                  else
                    OutlinedButton(
                      key: Key('admirer_reveal_${p.id}'),
                      onPressed: isBusy ? null : onReveal,
                      child: Text(
                        isBusy
                            ? 'Révélation...'
                            : 'Révéler ($revealCostCauris Cauris)',
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
