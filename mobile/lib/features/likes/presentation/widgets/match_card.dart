import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/trust_badge.dart';
import '../../../discover/data/discover_models.dart';
import '../../../discover/presentation/widgets/discover_avatar_image.dart';

class MatchCard extends StatelessWidget {
  const MatchCard({
    super.key,
    required this.match,
    required this.appConfig,
    required this.onTapCard,
    required this.onOpenChat,
    required this.onOpenSafety,
  });

  final MatchModel match;
  final AppConfig appConfig;
  final VoidCallback onTapCard;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenSafety;

  @override
  Widget build(BuildContext context) {
    final partner = match.partner;
    final resolvedAvatar = appConfig.resolveMediaUrl(partner.avatarUrl);
    final lastMsg = match.lastMessage;

    return Card(
      key: Key('match_card_${match.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTapCard,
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
                    name: partner.name,
                  ),
                  if (partner.onlineStatus)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC1F1510),
                          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            SizedBox(
                              width: 8,
                              height: 8,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: AkwabaColors.onlinePulse,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'En ligne',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: const Color(0x991F1510),
                      shape: const CircleBorder(),
                      child: IconButton(
                        key: Key('match_safety_${partner.id}'),
                        onPressed: onOpenSafety,
                        icon: const Icon(
                          Icons.shield_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                        tooltip: 'Signaler / Bloquer',
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        padding: EdgeInsets.zero,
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
                          '${partner.name}, ${partner.age}',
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
                          color: AkwabaColors.terracottaSoft,
                          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                        ),
                        child: Text(
                          '${match.compatibilityScore}%',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AkwabaColors.terracottaDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: TrustBadge(
                        verified225: partner.verified225,
                        trustScore: partner.trustScore,
                        onlineStatus: partner.onlineStatus,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${partner.commune} • ${partner.intention}',
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (lastMsg != null &&
                      lastMsg.content.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      lastMsg.content,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    key: Key('match_open_chat_${match.id}'),
                    onPressed: onOpenChat,
                    child: const Text('Discuter gratuitement'),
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
