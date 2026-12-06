import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../../auth/application/auth_controller.dart';
import '../../application/safety_controller.dart';
import '../../data/safety_models.dart';
import '../screens/safety_verification_screen.dart';

class SafetySelfieCard extends ConsumerWidget {
  const SafetySelfieCard({
    super.key,
    this.embedded = true,
  });

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final safetyState = ref.watch(safetyControllerProvider);
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final challengeResp = safetyState.challengeResponse;
    final challenge = challengeResp?.challenge ??
        const SelfieChallenge(
          code: 'VICTORY_CHIN',
          label: 'Fais le signe V (victoire) à côté de ton sourire',
          tip: 'Assure-toi que ton visage et le geste sont bien éclairés.',
        );
    final latest = challengeResp?.latestVerification;
    final isVerified225 =
        (challengeResp?.verified225 ?? false) || (user?.verified225 ?? false);
    final aiVisionEnabled = challengeResp?.aiVisionEnabled ?? false;

    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.verified_user_outlined,
                  color: AkwabaColors.lagoon,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Vérification Selfie 225',
                    style: textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (embedded)
                  TextButton(
                    key: const Key('safety_open_fullscreen_button'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SafetyVerificationScreen(),
                        ),
                      );
                    },
                    child: const Text('Détails'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            _QueueIndicatorBadge(aiVisionEnabled: aiVisionEnabled),
            const SizedBox(height: 10),
            _StatusBanner(
              isVerified225: isVerified225,
              latest: latest,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AkwabaColors.warm,
                borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                border: Border.all(color: AkwabaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Défi du jour (${challenge.code}) :',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.terracottaDeep,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '« ${challenge.label} »',
                    style: textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    challenge.tip,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (safetyState.pendingImageBytes != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AkwabaColors.surfaceTinted,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(color: AkwabaColors.borderStrong),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Cliché prêt à envoyer',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AkwabaColors.ink,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton.icon(
                          key: const Key('safety_remove_selfie_button'),
                          onPressed: safetyState.isSubmitting
                              ? null
                              : () => ref
                                  .read(safetyControllerProvider.notifier)
                                  .clearPendingSelfie(),
                          icon: const Icon(Icons.close, size: 16),
                          label: const Text('Retirer'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                      child: Image.memory(
                        safetyState.pendingImageBytes!,
                        height: 180,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          height: 120,
                          color: AkwabaColors.warm,
                          alignment: Alignment.center,
                          child: const Text(
                            'Aperçu cliché prêt (JPEG/PNG/WebP)',
                            style: TextStyle(color: AkwabaColors.inkSoft),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (safetyState.errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              _FeedbackBanner(
                message: safetyState.errorMessage!,
                isError: true,
              ),
            ] else if (safetyState.infoMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              _FeedbackBanner(
                message: safetyState.infoMessage!,
                isError: false,
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const Key('safety_camera_button'),
                  onPressed: safetyState.isSubmitting
                      ? null
                      : () => ref
                          .read(safetyControllerProvider.notifier)
                          .pickSelfie(source: ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Caméra live'),
                ),
                OutlinedButton.icon(
                  key: const Key('safety_gallery_button'),
                  onPressed: safetyState.isSubmitting
                      ? null
                      : () => ref
                          .read(safetyControllerProvider.notifier)
                          .pickSelfie(source: ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Importer un selfie'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const Key('safety_submit_selfie_button'),
              onPressed: safetyState.pendingImageDataUri == null ||
                      safetyState.isSubmitting
                  ? null
                  : () => ref
                      .read(safetyControllerProvider.notifier)
                      .submitSelfie(),
              icon: safetyState.isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.shield_outlined),
              label: Text(
                safetyState.isSubmitting
                    ? 'Envoi en cours...'
                    : 'Envoyer le Selfie 225',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueIndicatorBadge extends StatelessWidget {
  const _QueueIndicatorBadge({required this.aiVisionEnabled});

  final bool aiVisionEnabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(
          aiVisionEnabled ? Icons.auto_awesome_outlined : Icons.fact_check_outlined,
          size: 15,
          color: AkwabaColors.inkMuted,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            aiVisionEnabled
                ? 'Analyse IA Vision Bouclier Babi active'
                : 'File de modération Bouclier Babi active',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AkwabaColors.inkMuted,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.isVerified225,
    required this.latest,
  });

  final bool isVerified225;
  final VerificationSubmission? latest;

  @override
  Widget build(BuildContext context) {
    if (isVerified225 || (latest?.isVerified ?? false)) {
      final note = latest?.reviewerNote.isNotEmpty == true
          ? latest!.reviewerNote
          : (latest?.aiReason.isNotEmpty == true
              ? latest!.aiReason
              : 'Identité confirmée par Bouclier Babi.');
      return _BannerBox(
        title: 'Vérifié 225 ✓',
        body: note,
        bg: AkwabaColors.lagoonSoft,
        border: AkwabaColors.lagoon.withValues(alpha: 0.3),
        fg: AkwabaColors.lagoon,
        icon: Icons.verified_rounded,
      );
    }

    if (latest?.isRejected ?? false) {
      final note = latest!.reviewerNote.isNotEmpty
          ? latest!.reviewerNote
          : (latest!.aiReason.isNotEmpty
              ? latest!.aiReason
              : 'Le geste ou le visage n’a pas pu être validé.');
      return _BannerBox(
        title: 'Selfie refusé — nouvel essai requis',
        body: note,
        bg: AkwabaColors.dangerBg,
        border: AkwabaColors.dangerBorder,
        fg: AkwabaColors.danger,
        icon: Icons.error_outline_rounded,
      );
    }

    if (latest?.isPending ?? false) {
      final note = latest!.aiReason.isNotEmpty
          ? latest!.aiReason
          : 'Cliché reçu — vérification en cours par notre équipe.';
      return _BannerBox(
        title: 'En attente de modération',
        body: note,
        bg: AkwabaColors.goldSoft,
        border: AkwabaColors.gold.withValues(alpha: 0.4),
        fg: AkwabaColors.ink,
        icon: Icons.hourglass_top_rounded,
      );
    }

    return _BannerBox(
      title: 'Badge Vérifié 225 non activé (+25 pts)',
      body:
          'Complétez le défi du jour avec un selfie net pour activer le badge Vérifié 225.',
      bg: AkwabaColors.surfaceTinted,
      border: AkwabaColors.border,
      fg: AkwabaColors.inkSoft,
      icon: Icons.shield_outlined,
    );
  }
}

class _BannerBox extends StatelessWidget {
  const _BannerBox({
    required this.title,
    required this.body,
    required this.bg,
    required this.border,
    required this.fg,
    required this.icon,
  });

  final String title;
  final String body;
  final Color bg;
  final Color border;
  final Color fg;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AkwabaRadii.sm),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 12,
                    color: fg,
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

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isError ? AkwabaColors.dangerBg : AkwabaColors.lagoonSoft,
        borderRadius: BorderRadius.circular(AkwabaRadii.sm),
        border: Border.all(
          color: isError ? AkwabaColors.dangerBorder : AkwabaColors.lagoon,
        ),
      ),
      child: Text(
        message,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isError ? AkwabaColors.danger : AkwabaColors.lagoon,
        ),
      ),
    );
  }
}
