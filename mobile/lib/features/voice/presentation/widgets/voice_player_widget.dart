import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/akwaba_theme.dart';
import '../../../../core/widgets/french_formatters.dart';
import '../../application/voice_player_controller.dart';

class VoicePlayerWidget extends ConsumerStatefulWidget {
  const VoicePlayerWidget({
    super.key,
    required this.trackId,
    required this.voiceUrl,
    required this.durationSec,
    this.label = 'Note vocale',
    this.lightMode = false,
  });

  static const List<int> waveHeights = <int>[
    38,
    64,
    92,
    52,
    84,
    44,
    96,
    68,
    50,
    88,
    60,
    78,
    46,
    66,
  ];

  final String trackId;
  final String voiceUrl;
  final int durationSec;
  final String label;
  final bool lightMode;

  @override
  ConsumerState<VoicePlayerWidget> createState() => _VoicePlayerWidgetState();
}

class _VoicePlayerWidgetState extends ConsumerState<VoicePlayerWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(voicePlayerControllerProvider);
    final isActive = playback.activeId == widget.trackId;
    final isPlaying = isActive && playback.isPlaying;
    final isLoading = isActive && playback.isLoading;

    if (isPlaying && !_animController.isAnimating) {
      _animController.repeat(reverse: true);
    } else if (!isPlaying && _animController.isAnimating) {
      _animController.stop();
      _animController.value = 0;
    }

    final displaySec = isActive && playback.duration.inSeconds > 0
        ? playback.duration.inSeconds
        : widget.durationSec;
    final progress = isActive ? playback.progress : 0.0;
    final litCount = (progress * VoicePlayerWidget.waveHeights.length).ceil();

    final bgColor = widget.lightMode
        ? AkwabaColors.warm
        : Colors.white.withValues(alpha: 0.14);
    final borderColor = widget.lightMode
        ? AkwabaColors.border
        : Colors.white.withValues(alpha: 0.24);
    final buttonBg = widget.lightMode
        ? AkwabaColors.terracotta
        : const Color(0xFFF6C36B);
    final buttonFg = widget.lightMode ? Colors.white : AkwabaColors.ink;
    final activeBarColor = widget.lightMode
        ? AkwabaColors.terracotta
        : const Color(0xFFF6C36B);
    final inactiveBarColor = widget.lightMode
        ? AkwabaColors.borderStrong
        : Colors.white.withValues(alpha: 0.34);
    final textColor =
        widget.lightMode ? AkwabaColors.inkSoft : Colors.white;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AkwabaRadii.md),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 38,
            height: 38,
            child: Material(
              color: buttonBg,
              shape: const CircleBorder(),
              child: InkWell(
                key: Key('voice_play_button_${widget.trackId}'),
                customBorder: const CircleBorder(),
                onTap: isLoading
                    ? null
                    : () => ref
                        .read(voicePlayerControllerProvider.notifier)
                        .play(widget.trackId, widget.voiceUrl),
                child: Center(
                  child: isLoading
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: buttonFg,
                          ),
                        )
                      : Icon(
                          isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: buttonFg,
                          size: 22,
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AnimatedBuilder(
                  animation: _animController,
                  builder: (context, _) {
                    return SizedBox(
                      height: 18,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List<Widget>.generate(
                          VoicePlayerWidget.waveHeights.length,
                          (index) {
                            final basePct =
                                VoicePlayerWidget.waveHeights[index] / 100.0;
                            final bounce = isPlaying
                                ? (0.72 +
                                    0.28 *
                                        math.sin(
                                          (_animController.value * math.pi * 2) +
                                              index * 0.65,
                                        ).abs())
                                : 1.0;
                            final barHeight =
                                (16.0 * basePct * bounce).clamp(4.0, 18.0);
                            final isLit = index < litCount;
                            return Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 1.5),
                                child: Container(
                                  height: barHeight,
                                  decoration: BoxDecoration(
                                    color: isLit
                                        ? activeBarColor
                                        : inactiveBarColor,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    backgroundColor: inactiveBarColor,
                    valueColor: AlwaysStoppedAnimation<Color>(activeBarColor),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.label} • ${FrenchFormatters.formatDuration(displaySec)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: textColor,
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
