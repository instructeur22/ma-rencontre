import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/config/app_config.dart';
import '../data/voice_models.dart';

abstract interface class AudioPlayerAdapter {
  Stream<Duration> get positionStream;

  Stream<Duration?> get durationStream;

  Stream<PlayerState> get playerStateStream;

  Future<Duration?> setUrl(String url);

  Future<void> play();

  Future<void> pause();

  Future<void> stop();

  Future<void> seek(Duration position);

  Future<void> dispose();
}

class JustAudioPlayerAdapter implements AudioPlayerAdapter {
  JustAudioPlayerAdapter({AudioPlayer? player})
      : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration?> get durationStream => _player.durationStream;

  @override
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;

  @override
  Future<Duration?> setUrl(String url) => _player.setUrl(url);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> dispose() => _player.dispose();
}

final audioPlayerAdapterProvider = Provider<AudioPlayerAdapter>((ref) {
  final adapter = JustAudioPlayerAdapter();
  ref.onDispose(() {
    adapter.dispose();
  });
  return adapter;
});

class VoicePlayerController extends Notifier<VoicePlaybackState> {
  final StreamController<VoicePlaybackState> _playbackStreamController =
      StreamController<VoicePlaybackState>.broadcast();

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  int _playEpoch = 0;

  AudioPlayerAdapter get _player => ref.read(audioPlayerAdapterProvider);
  AppConfig get _config => ref.read(appConfigProvider);

  Stream<VoicePlaybackState> get playbackStream =>
      _playbackStreamController.stream;

  @override
  VoicePlaybackState build() {
    _positionSub?.cancel();
    _durationSub?.cancel();
    _playerStateSub?.cancel();

    _positionSub = _player.positionStream.listen((position) {
      if (state.activeId == null) {
        return;
      }
      _emitState(state.copyWith(position: position));
    });

    _durationSub = _player.durationStream.listen((duration) {
      if (state.activeId == null || duration == null) {
        return;
      }
      _emitState(state.copyWith(duration: duration));
    });

    _playerStateSub = _player.playerStateStream.listen((playerState) {
      if (state.activeId == null) {
        return;
      }
      if (playerState.processingState == ProcessingState.completed) {
        final finalPos =
            state.duration > Duration.zero ? state.duration : state.position;
        _emitState(
          state.copyWith(
            isPlaying: false,
            isLoading: false,
            completed: true,
            position: finalPos,
          ),
        );
        unawaited(_player.pause().catchError((_) {}));
      } else {
        final isLoading =
            playerState.processingState == ProcessingState.loading ||
                playerState.processingState == ProcessingState.buffering;
        _emitState(
          state.copyWith(
            isPlaying: playerState.playing,
            isLoading: isLoading,
          ),
        );
      }
    });

    ref.onDispose(() {
      _positionSub?.cancel();
      _durationSub?.cancel();
      _playerStateSub?.cancel();
      if (!_playbackStreamController.isClosed) {
        _playbackStreamController.close();
      }
    });

    return const VoicePlaybackState();
  }

  void _emitState(VoicePlaybackState next) {
    state = next;
    if (!_playbackStreamController.isClosed) {
      _playbackStreamController.add(next);
    }
  }

  Future<void> play(String id, String rawUrl) async {
    final resolvedUrl = _config.resolveMediaUrl(rawUrl);
    if (resolvedUrl == null || resolvedUrl.isEmpty) {
      _emitState(
        VoicePlaybackState(
          activeId: id,
          isPlaying: false,
          isLoading: false,
          errorMessage: 'Note vocale indisponible.',
        ),
      );
      return;
    }

    if (state.activeId == id &&
        state.activeUrl == resolvedUrl &&
        state.errorMessage == null) {
      if (state.isPlaying) {
        await pause();
        return;
      }
      final epoch = _playEpoch;
      try {
        if (state.completed) {
          await _player.seek(Duration.zero);
          if (!ref.mounted || epoch != _playEpoch) {
            return;
          }
          _emitState(
            state.copyWith(
              position: Duration.zero,
              completed: false,
              isPlaying: true,
              clearError: true,
            ),
          );
          await _player.play();
          return;
        }
        _emitState(state.copyWith(isPlaying: true, clearError: true));
        await _player.play();
        return;
      } catch (_) {
        if (!ref.mounted || epoch != _playEpoch) {
          return;
        }
        _emitState(
          state.copyWith(
            isPlaying: false,
            isLoading: false,
            errorMessage: 'Impossible de lire cette note vocale.',
          ),
        );
        return;
      }
    }

    final epoch = ++_playEpoch;
    if (state.activeId != null) {
      try {
        await _player.stop();
      } catch (_) {
        // Best-effort cleanup of previous track before loading the new track.
      }
      if (!ref.mounted || epoch != _playEpoch) {
        return;
      }
    }

    _emitState(
      VoicePlaybackState(
        activeId: id,
        activeUrl: resolvedUrl,
        isLoading: true,
        isPlaying: false,
      ),
    );

    try {
      final loadedDuration = await _player.setUrl(resolvedUrl);
      if (!ref.mounted || epoch != _playEpoch) {
        return;
      }
      _emitState(
        state.copyWith(
          isLoading: false,
          isPlaying: true,
          duration: loadedDuration ?? Duration.zero,
          position: Duration.zero,
          completed: false,
          clearError: true,
        ),
      );
      await _player.play();
    } catch (_) {
      if (!ref.mounted || epoch != _playEpoch) {
        return;
      }
      _emitState(
        VoicePlaybackState(
          activeId: id,
          activeUrl: resolvedUrl,
          isPlaying: false,
          isLoading: false,
          errorMessage: 'Impossible de lire cette note vocale.',
        ),
      );
    }
  }

  Future<void> pause() async {
    final epoch = _playEpoch;
    try {
      await _player.pause();
    } catch (_) {
      if (!ref.mounted || epoch != _playEpoch) {
        return;
      }
      _emitState(
        state.copyWith(
          isPlaying: false,
          isLoading: false,
          errorMessage: 'Impossible de lire cette note vocale.',
        ),
      );
      return;
    }
    if (!ref.mounted || epoch != _playEpoch) {
      return;
    }
    _emitState(state.copyWith(isPlaying: false, isLoading: false));
  }

  Future<void> stop() async {
    final epoch = ++_playEpoch;
    try {
      await _player.stop();
    } catch (_) {
      // Best-effort native stop cleanup.
    }
    if (!ref.mounted || epoch != _playEpoch) {
      return;
    }
    _emitState(const VoicePlaybackState());
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
    if (!ref.mounted) {
      return;
    }
    _emitState(state.copyWith(position: position, completed: false));
  }
}

final voicePlayerControllerProvider =
    NotifierProvider<VoicePlayerController, VoicePlaybackState>(
  VoicePlayerController.new,
);
