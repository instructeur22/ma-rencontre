import 'package:flutter/material.dart';

import '../theme/akwaba_theme.dart';

class TrustBadge extends StatelessWidget {
  const TrustBadge({
    super.key,
    required this.verified225,
    required this.trustScore,
    this.onlineStatus = false,
  });

  final bool verified225;
  final int trustScore;
  final bool onlineStatus;

  @override
  Widget build(BuildContext context) {
    final label = verified225 ? 'Vérifié 225' : 'Membre';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: verified225 ? AkwabaColors.lagoonSoft : AkwabaColors.warm,
        borderRadius: BorderRadius.circular(AkwabaRadii.pill),
        border: Border.all(
          color: verified225
              ? AkwabaColors.lagoon.withValues(alpha: 0.3)
              : AkwabaColors.borderStrong,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (onlineStatus) ...<Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AkwabaColors.onlinePulse,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (verified225) ...<Widget>[
            const Icon(
              Icons.verified_user_outlined,
              size: 14,
              color: AkwabaColors.lagoon,
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              '$label • $trustScore/100',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: verified225 ? AkwabaColors.lagoon : AkwabaColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
