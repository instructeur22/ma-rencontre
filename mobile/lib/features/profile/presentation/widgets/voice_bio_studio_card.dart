import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../voice/data/voice_models.dart';
import '../../../voice/data/voice_recorder_service.dart';
import '../../../voice/presentation/widgets/voice_player_widget.dart';
import '../../application/profile_controller.dart';

class VoiceBioStudioCard extends ConsumerStatefulWidget {
  const VoiceBioStudioCard({super.key});

  @override
  ConsumerState<VoiceBioStudioCard> createState() =>
      _VoiceBioStudioCardState();
}

class _VoiceBioStudioCardState extends ConsumerState<VoiceBioStudioCard> {
  bool _isRecording = false;
  bool _isStarting = false;
  bool _isStopping = false;
  int _elapsedSec = 0;
  double _amplitude = 0.0;
  String? _localError;
  Timer? _elapsedTimer;
  StreamSubscription<double>? _ampSub;

  @override
  void initState() {
    super.initState();
    final recorder = ref.read(voiceRecorderServiceProvider);
    _ampSub = recorder.amplitudeStream.listen((value) {
      if (mounted && _isRecording) {
        setState(() => _amplitude = value);
      }
    });
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _ampSub?.cancel();
    super.dispose();
  }

  void _stopTimers() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  void _handleAutoStop(RecordedClip? clip) {
    if (!mounted) {
      return;
    }
    if (_isStopping && clip == null) {
      return;
    }
    _stopTimers();
    setState(() {
      _isStarting = false;
      _isRecording = false;
      _isStopping = false;
      _amplitude = 0.0;
      if (clip == null) {
        _localError = 'Impossible de finaliser l’enregistrement.';
      }
    });
    if (clip != null) {
      unawaited(_uploadClip(clip));
    }
  }

  Future<void> _toggleRecording() async {
    if (_isStarting || _isStopping) {
      return;
    }
    final recorder = ref.read(voiceRecorderServiceProvider);
    if (_isRecording) {
      _stopTimers();
      setState(() {
        _isRecording = false;
        _isStopping = true;
        _amplitude = 0.0;
      });
      try {
        final clip = await recorder.stop();
        if (clip != null && mounted) {
          await _uploadClip(clip);
        }
      } on VoiceRecorderException catch (e) {
        if (mounted) {
          setState(() => _localError = e.message);
        }
      } catch (_) {
        if (mounted) {
          setState(() => _localError = 'Impossible de finaliser l’enregistrement.');
        }
      } finally {
        if (mounted) {
          setState(() => _isStopping = false);
        }
      }
      return;
    }

    setState(() {
      _isStarting = true;
      _localError = null;
      _elapsedSec = 0;
      _amplitude = 0.0;
    });

    try {
      await recorder.start(
        maxDuration: const Duration(
          seconds: VoiceRecorderService.profileMaxDurationSec,
        ),
        onAutoStop: _handleAutoStop,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _isStarting = false;
        _isRecording = true;
      });
      _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _isRecording) {
          setState(() => _elapsedSec++);
        }
      });
    } on VoiceRecorderException catch (e) {
      if (mounted) {
        setState(() {
          _isStarting = false;
          _localError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isStarting = false;
          _localError = 'Impossible de démarrer le micro.';
        });
      }
    }
  }

  Future<void> _uploadClip(RecordedClip clip) async {
    try {
      await ref.read(profileControllerProvider.notifier).uploadVoice(clip);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bio vocale enregistrée !')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _localError = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _localError = 'Impossible d’envoyer votre bio vocale.',
        );
      }
    }
  }

  Future<void> _uploadDemoClip() async {
    if (_isRecording || _isStarting || _isStopping) {
      return;
    }
    setState(() => _localError = null);
    final clip =
        ref.read(voiceRecorderServiceProvider).generateDemoVoiceClip();
    await _uploadClip(clip);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final profileState = ref.watch(profileControllerProvider);
    final user = authState.user;
    if (user == null) {
      return const SizedBox.shrink();
    }

    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.mic_none_rounded, color: AkwabaColors.terracotta),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'La Voix d\'Abidjan (Bio Vocale 30s)',
                    style: textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Les profils avec note vocale obtiennent +32 % de réponses sincères.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (user.voiceNoteUrl.isNotEmpty)
              VoicePlayerWidget(
                trackId: 'profile_my_voice',
                voiceUrl: user.voiceNoteUrl,
                durationSec: user.voiceDurationSec > 0 ? user.voiceDurationSec : 1,
                label: 'Ma bio vocale',
                lightMode: true,
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AkwabaColors.warm,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                ),
                child: const Text(
                  'Aucune note vocale enregistrée.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AkwabaColors.inkSoft,
                  ),
                ),
              ),
            if (_isRecording) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AkwabaColors.terracottaSoft,
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  border: Border.all(
                    color: AkwabaColors.terracotta.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.fiber_manual_record,
                          size: 14,
                          color: AkwabaColors.terracotta,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Enregistrement en cours • ${FrenchFormatters.formatDuration(_elapsedSec)} / 0:30',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: AkwabaColors.terracottaDeep,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: _amplitude.clamp(0.08, 1.0),
                        minHeight: 6,
                        backgroundColor: Colors.white,
                        color: AkwabaColors.terracotta,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_localError != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _localError!,
                style: const TextStyle(
                  color: AkwabaColors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('voice_bio_record_button'),
              onPressed: profileState.isUploadingVoice ||
                      _isStarting ||
                      _isStopping
                  ? null
                  : _toggleRecording,
              icon: profileState.isUploadingVoice
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(_isRecording ? Icons.stop_rounded : Icons.mic_rounded),
              label: Text(
                profileState.isUploadingVoice
                    ? 'Envoi de votre voix...'
                    : (_isRecording
                        ? 'Terminer l’enregistrement'
                        : 'Enregistrer ma voix'),
              ),
            ),
            if (authState.publicConfig.demoEnabled) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('voice_bio_demo_button'),
                onPressed: profileState.isUploadingVoice ||
                        _isRecording ||
                        _isStarting ||
                        _isStopping
                    ? null
                    : _uploadDemoClip,
                icon: const Icon(Icons.graphic_eq_rounded, size: 18),
                label: const Text('Tester avec audio démo'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
