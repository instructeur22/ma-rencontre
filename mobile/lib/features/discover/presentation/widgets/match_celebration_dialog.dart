import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../data/discover_models.dart';
import 'discover_avatar_image.dart';

Future<void> showMatchCelebrationDialog(
  BuildContext context, {
  required MatchModel match,
  required String? currentUserAvatarUrl,
  required String currentUserName,
  required AppConfig appConfig,
  void Function(String matchId)? onOpenChat,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return MatchCelebrationDialog(
        match: match,
        currentUserAvatarUrl: currentUserAvatarUrl,
        currentUserName: currentUserName,
        appConfig: appConfig,
        onOpenChat: () {
          Navigator.of(dialogContext).pop();
          onOpenChat?.call(match.id);
        },
        onContinue: () => Navigator.of(dialogContext).pop(),
      );
    },
  );
}

class MatchCelebrationDialog extends StatelessWidget {
  const MatchCelebrationDialog({
    super.key,
    required this.match,
    required this.currentUserAvatarUrl,
    required this.currentUserName,
    required this.appConfig,
    required this.onOpenChat,
    required this.onContinue,
  });

  final MatchModel match;
  final String? currentUserAvatarUrl;
  final String currentUserName;
  final AppConfig appConfig;
  final VoidCallback onOpenChat;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final partner = match.partner;
    final score = match.compatibilityScore > 0
        ? match.compatibilityScore
        : (partner.compatibility?.score ?? 90);
    final meResolved = appConfig.resolveMediaUrl(currentUserAvatarUrl);
    final partnerResolved = appConfig.resolveMediaUrl(partner.avatarUrl);

    return Dialog(
      backgroundColor: AkwabaColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AkwabaRadii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'ALCHIMIE RÉCIPROQUE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: AkwabaColors.terracotta,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Akwaba, c\'est un Match !',
                style: Theme.of(context).textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Vous et ${partner.name} partagez $score% d\'alchimie.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  _MatchAvatarCircle(
                    resolvedUrl: meResolved,
                    name: currentUserName,
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: AkwabaColors.terracottaSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.favorite_rounded,
                      color: AkwabaColors.terracotta,
                      size: 22,
                    ),
                  ),
                  _MatchAvatarCircle(
                    resolvedUrl: partnerResolved,
                    name: partner.name,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('match_modal_open_chat_button'),
                  onPressed: onOpenChat,
                  child: const Text('Écrire dans le Salon Privé'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('match_modal_continue_button'),
                  onPressed: onContinue,
                  child: const Text('Continuer à découvrir'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchAvatarCircle extends StatelessWidget {
  const _MatchAvatarCircle({
    required this.resolvedUrl,
    required this.name,
  });

  final String? resolvedUrl;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AkwabaColors.terracotta, width: 2.5),
      ),
      child: ClipOval(
        child: DiscoverAvatarImage(
          resolvedUrl: resolvedUrl,
          name: name,
          width: 68,
          height: 68,
        ),
      ),
    );
  }
}
