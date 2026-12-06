import 'package:flutter/material.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../data/auth_models.dart';

class SandboxStatusPill extends StatelessWidget {
  const SandboxStatusPill({
    super.key,
    required this.health,
    this.isChecking = false,
    this.onRetry,
  });

  final HealthStatus? health;
  final bool isChecking;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isOnline = health != null && health!.success;

    final Color bgColor;
    final Color borderColor;
    final Color dotColor;
    final Color textColor;
    final String label;

    if (isChecking && !isOnline) {
      bgColor = AkwabaColors.warm;
      borderColor = AkwabaColors.border;
      dotColor = AkwabaColors.gold;
      textColor = AkwabaColors.inkSoft;
      label = 'Connexion au serveur Render...';
    } else if (isOnline) {
      bgColor = AkwabaColors.lagoonSoft;
      borderColor = AkwabaColors.lagoon.withValues(alpha: 0.28);
      dotColor = AkwabaColors.onlinePulse;
      textColor = AkwabaColors.lagoon;
      label =
          'Sandbox Render • En ligne (${health!.geniusPayMode} • ${health!.whatsappOtpMode})';
    } else {
      bgColor = AkwabaColors.dangerBg;
      borderColor = AkwabaColors.dangerBorder;
      dotColor = AkwabaColors.danger;
      textColor = AkwabaColors.dangerDark;
      label = 'Serveur en veille / hors ligne — Réessayer';
    }

    return InkWell(
      onTap: isOnline ? null : onRetry,
      borderRadius: BorderRadius.circular(AkwabaRadii.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AkwabaRadii.pill),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
