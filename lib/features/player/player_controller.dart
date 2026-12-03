import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:palette_generator/palette_generator.dart';
import '../../core/liquid_glass/ambient_mesh_background.dart';
import '../../core/theme/app_theme.dart';
import '../../data/api/lyrics_client.dart';
import '../../data/api/ytmusic_client.dart';
import '../../data/audio/anarel_audio_handler.dart';
import '../../data/audio/audio_stream_resolver.dart';
import '../../data/db/local_database.dart';
import '../../data/models/music_models.dart';

enum PlayerRepeatMode { off, all, one }

class PlayerState {
  final MusicTrack? currentTrack;
  final List<MusicTrack> queue;
  final bool isPlaying;
  final bool isLoading;
  final Duration position;
  final Duration duration;
  final PlayerRepeatMode repeatMode;
  final bool isShuffle;
  final double speed;
  final double pitch;
  final LyricsData? lyrics;
  final bool isLoadingLyrics;
  final Duration? sleepTimerRemaining;
  final Duration? loopPointA;
  final Duration? loopPointB;
  final bool eqEnabled;
  final double bassBoost; // 0.0 to 1.0
  final String? errorMessage;

  const PlayerState({
    this.currentTrack,
    this.queue = const [],
    this.isPlaying = false,
    this.isLoading = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.repeatMode = PlayerRepeatMode.off,
    this.isShuffle = false,
    this.speed = 1.0,
    this.pitch = 1.0,
    this.lyrics,
    this.isLoadingLyrics = false,
    this.sleepTimerRemaining,
    this.loopPointA,
    this.loopPointB,
    this.eqEnabled = false,
    this.bassBoost = 0.0,
    this.errorMessage,
  });

  PlayerState copyWith({
    MusicTrack? currentTrack,
    List<MusicTrack>? queue,
    bool? isPlaying,
    bool? isLoading,
    Duration? position,
    Duration? duration,
    PlayerRepeatMode? repeatMode,
    bool? isShuffle,
    double? speed,
    double? pitch,
    LyricsData? lyrics,
    bool clearLyrics = false,
    bool? isLoadingLyrics,
    Duration? sleepTimerRemaining,
    bool clearSleepTimer = false,
    Duration? loopPointA,
    Duration? loopPointB,
    bool clearAbLoop = false,
    bool? eqEnabled,
    double? bassBoost,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlayerState(
      currentTrack: currentTrack ?? this.currentTrack,
      queue: queue ?? this.queue,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      repeatMode: repeatMode ?? this.repeatMode,
      isShuffle: isShuffle ?? this.isShuffle,
      speed: speed ?? this.speed,
      pitch: pitch ?? this.pitch,
      lyrics: clearLyrics ? null : (lyrics ?? this.lyrics),
      isLoadingLyrics: isLoadingLyrics ?? this.isLoadingLyrics,
      sleepTimerRemaining: clearSleepTimer
          ? null
          : (sleepTimerRemaining ?? this.sleepTimerRemaining),
      loopPointA: clearAbLoop ? null : (loopPointA ?? this.loopPointA),
      loopPointB: clearAbLoop ? null : (loopPointB ?? this.loopPointB),
      eqEnabled: eqEnabled ?? this.eqEnabled,
      bassBoost: bassBoost ?? this.bassBoost,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Set in main.dart after AudioService.init()
final audioHandlerProvider = Provider<AnarelAudioHandler>((ref) {
  throw UnimplementedError('audioHandlerProvider must be overridden in main()');
});

class PlayerController extends StateNotifier<PlayerState> {
  final Ref _ref;
  final AnarelAudioHandler _handler;
  final AudioStreamResolver _resolver;
  final YTMusicClient _ytm;
  final LyricsClient _lyricsClient;
  final LocalDatabase _db;

  int _playRequestId = 0;
  int _consecutiveErrors = 0;
  Timer? _sleepTimer;
  StreamSubscription? _posSub;
  StreamSubscription? _durSub;
  StreamSubscription? _playingSub;

  PlayerController(
    this._ref,
    this._handler,
    this._resolver,
    this._ytm,
    this._lyricsClient,
    this._db,
  ) : super(const PlayerState()) {
    _handler.onSkipNextCallback = nextTrack;
    _handler.onSkipPreviousCallback = previousTrack;
    _handler.onTrackCompletedCallback = _onTrackCompleted;

    _posSub = _handler.player.positionStream.listen((pos) {
      // Handle A-B Loop if both markers are set
      final a = state.loopPointA;
      final b = state.loopPointB;
      if (a != null && b != null && b > a && pos >= b) {
        _handler.seek(a);
        return;
      }
      state = state.copyWith(position: pos);
    });

    _durSub = _handler.player.durationStream.listen((dur) {
      if (dur != null) {
        state = state.copyWith(duration: dur);
      }
    });

    _playingSub = _handler.player.playingStream.listen((playing) {
      state = state.copyWith(isPlaying: playing);
    });
  }

  Future<void> playTrack(
    MusicTrack track, {
    List<MusicTrack>? customQueue,
  }) async {
    final reqId = ++_playRequestId;
    final newQueue = customQueue != null && customQueue.isNotEmpty
        ? customQueue.where((t) => t.isPlayable).toList()
        : (state.queue.any((t) => t.id == track.id)
            ? state.queue
            : [track, ...state.queue]);

    state = state.copyWith(
      currentTrack: track,
      queue: newQueue,
      isLoading: true,
      position: Duration.zero,
      duration: Duration(seconds: track.durationSeconds),
      clearLyrics: true,
      clearAbLoop: true,
      clearError: true,
      isLoadingLyrics: true,
    );

    _updateAmbientPalette(track);
    unawaited(_db.recordPlay(track));
    unawaited(_fetchLyricsForTrack(track, reqId));

    try {
      // 1. Smart Offline Auto-Fallback: Check local file or downloaded DB first!
      MusicTrack effectiveTrack = track;
      if (!effectiveTrack.isOfflineAvailable && track.videoId != null) {
        final downloaded = await _db.getDownloadById(track.videoId!);
        if (downloaded != null && downloaded.isOfflineAvailable) {
          effectiveTrack = downloaded;
        }
      }

      if (reqId != _playRequestId) return;

      AudioSource source;
      if (effectiveTrack.isOfflineAvailable &&
          File(effectiveTrack.localAudioPath!).existsSync()) {
        source = AudioSource.file(effectiveTrack.localAudioPath!);
      } else if (effectiveTrack.videoId != null) {
        final settings = _ref.read(glassSettingsProvider);
        final resolved = await _resolver.resolve(
          effectiveTrack.videoId!,
          quality: settings.downloadQuality,
        );
        if (reqId != _playRequestId) return;
        source = AudioSource.uri(resolved.url);
      } else {
        throw Exception('Track tidak memiliki sumber audio.');
      }

      await _handler.loadTrackSource(track: effectiveTrack, source: source);
      if (reqId != _playRequestId) return;

      await _handler.player.setSpeed(state.speed);
      if (Platform.isAndroid) {
        await _handler.player.setPitch(state.pitch);
      }

      _consecutiveErrors = 0;
      state = state.copyWith(
        currentTrack: effectiveTrack,
        isLoading: false,
        isPlaying: true,
      );

      // Auto-Radio: populate Up Next if queue only has 1 track and online
      if (customQueue == null &&
          state.queue.length <= 2 &&
          effectiveTrack.videoId != null) {
        unawaited(_populateAutoRadio(effectiveTrack.videoId!, reqId));
      }
    } catch (e) {
      if (reqId != _playRequestId) return;
      _consecutiveErrors++;
      state = state.copyWith(
        isLoading: false,
        isPlaying: false,
        errorMessage: 'Gagal memutar: $e',
      );
      if (_consecutiveErrors < 3 && state.queue.length > 1) {
        await Future.delayed(const Duration(milliseconds: 900));
        if (reqId == _playRequestId) nextTrack();
      }
    }
  }

  Future<void> _populateAutoRadio(String videoId, int reqId) async {
    try {
      final watch = await _ytm.getWatchPlaylist(videoId);
      if (reqId != _playRequestId) return;
      if (watch.tracks.isNotEmpty) {
        final existingIds = state.queue.map((t) => t.id).toSet();
        final extras =
            watch.tracks.where((t) => !existingIds.contains(t.id)).toList();
        if (extras.isNotEmpty) {
          state = state.copyWith(queue: [...state.queue, ...extras]);
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchLyricsForTrack(MusicTrack track, int reqId) async {
    try {
      final lyr = await _lyricsClient.fetchLyrics(track);
      if (reqId != _playRequestId) return;
      state = state.copyWith(lyrics: lyr, isLoadingLyrics: false);
    } catch (_) {
      if (reqId == _playRequestId) {
        state = state.copyWith(isLoadingLyrics: false);
      }
    }
  }

  Future<void> _updateAmbientPalette(MusicTrack track) async {
    try {
      ImageProvider? provider;
      if (track.localArtworkPath != null &&
          File(track.localArtworkPath!).existsSync()) {
        provider = FileImage(File(track.localArtworkPath!));
      } else if (track.thumbnailUrl.isNotEmpty) {
        provider = CachedNetworkImageProvider(track.thumbnailUrl);
      }
      if (provider == null) return;
      final gen = await PaletteGenerator.fromImageProvider(
        provider,
        size: const Size(120, 120),
        maximumColorCount: 8,
      );
      final colors = <Color>[
        gen.vibrantColor?.color ??
            gen.dominantColor?.color ??
            const Color(0xFFFF2828),
        gen.lightVibrantColor?.color ??
            gen.mutedColor?.color ??
            const Color(0xFF4F46E5),
        gen.darkVibrantColor?.color ?? const Color(0xFF0EA5E9),
      ];
      _ref.read(ambientPaletteProvider.notifier).state = colors;
    } catch (_) {}
  }

  void _onTrackCompleted() {
    if (state.repeatMode == PlayerRepeatMode.one) {
      _handler.seek(Duration.zero);
      _handler.play();
      return;
    }
    final idx = state.queue.indexWhere((t) => t.id == state.currentTrack?.id);
    if (state.repeatMode == PlayerRepeatMode.off &&
        !state.isShuffle &&
        idx >= state.queue.length - 1) {
      // Properly stop at end of queue when repeatMode == off
      _handler.pause();
      _handler.seek(Duration.zero);
      return;
    }
    nextTrack();
  }

  void togglePlayPause() {
    if (state.isPlaying) {
      _handler.pause();
    } else {
      _handler.play();
    }
  }

  void seek(Duration position) {
    _handler.seek(position);
    state = state.copyWith(position: position);
  }

  void seekRelative(int deltaSeconds) {
    final nextSec = (state.position.inSeconds + deltaSeconds)
        .clamp(0, math.max(state.duration.inSeconds, 1))
        .toInt();
    seek(Duration(seconds: nextSec));
  }

  void nextTrack() {
    if (state.queue.isEmpty) return;
    final currentIdx =
        state.queue.indexWhere((t) => t.id == state.currentTrack?.id);
    int nextIdx;
    if (state.isShuffle && state.queue.length > 1) {
      final rnd = math.Random();
      do {
        nextIdx = rnd.nextInt(state.queue.length);
      } while (nextIdx == currentIdx);
    } else if (currentIdx >= 0 && currentIdx + 1 < state.queue.length) {
      nextIdx = currentIdx + 1;
    } else {
      nextIdx = 0;
    }
    playTrack(state.queue[nextIdx], customQueue: state.queue);
  }

  void previousTrack() {
    if (state.position.inSeconds > 4) {
      seek(Duration.zero);
      return;
    }
    if (state.queue.isEmpty) return;
    final currentIdx =
        state.queue.indexWhere((t) => t.id == state.currentTrack?.id);
    final prevIdx = currentIdx > 0 ? currentIdx - 1 : state.queue.length - 1;
    playTrack(state.queue[prevIdx], customQueue: state.queue);
  }

  void toggleShuffle() => state = state.copyWith(isShuffle: !state.isShuffle);

  void cycleRepeatMode() {
    final next = switch (state.repeatMode) {
      PlayerRepeatMode.off => PlayerRepeatMode.all,
      PlayerRepeatMode.all => PlayerRepeatMode.one,
      PlayerRepeatMode.one => PlayerRepeatMode.off,
    };
    state = state.copyWith(repeatMode: next);
  }

  void addToQueue(MusicTrack track, {bool playNext = false}) {
    if (!track.isPlayable) return;
    final list = [...state.queue]..removeWhere((t) => t.id == track.id);
    if (playNext && state.currentTrack != null) {
      final idx = list.indexWhere((t) => t.id == state.currentTrack!.id);
      list.insert(idx >= 0 ? idx + 1 : 0, track);
    } else {
      list.add(track);
    }
    state = state.copyWith(queue: list);
  }

  void reorderQueue(int oldIndex, int newIndex) {
    final list = [...state.queue];
    if (newIndex > oldIndex) newIndex -= 1;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = state.copyWith(queue: list);
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= state.queue.length) return;
    final list = [...state.queue]..removeAt(index);
    state = state.copyWith(queue: list);
  }

  Future<void> setSpeedAndPitch({double? speed, double? pitch}) async {
    final nextSpeed = (speed ?? state.speed).clamp(0.5, 2.0);
    final nextPitch = (pitch ?? state.pitch).clamp(0.5, 1.5);
    await _handler.player.setSpeed(nextSpeed);
    if (Platform.isAndroid) {
      await _handler.player.setPitch(nextPitch);
    }
    state = state.copyWith(speed: nextSpeed, pitch: nextPitch);
  }

  void setLoopPointA() {
    state = state.copyWith(loopPointA: state.position);
  }

  void setLoopPointB() {
    if (state.loopPointA != null && state.position > state.loopPointA!) {
      state = state.copyWith(loopPointB: state.position);
    }
  }

  void clearAbLoop() => state = state.copyWith(clearAbLoop: true);

  void startSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    state = state.copyWith(sleepTimerRemaining: duration);
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final rem = state.sleepTimerRemaining;
      if (rem == null || rem.inSeconds <= 1) {
        timer.cancel();
        _handler.pause();
        _handler.player.setVolume(1.0);
        state = state.copyWith(clearSleepTimer: true);
      } else {
        // Gentle 5-second fade out before stopping
        if (rem.inSeconds <= 5) {
          _handler.player.setVolume((rem.inSeconds / 5.0).clamp(0.05, 1.0));
        }
        state = state.copyWith(
          sleepTimerRemaining: Duration(seconds: rem.inSeconds - 1),
        );
      }
    });
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _handler.player.setVolume(1.0);
    state = state.copyWith(clearSleepTimer: true);
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    if (Platform.isAndroid) {
      await _handler.equalizer.setEnabled(enabled);
    }
    state = state.copyWith(eqEnabled: enabled);
  }

  Future<void> setBassBoost(double value) async {
    if (Platform.isAndroid) {
      await _handler.loudnessEnhancer.setEnabled(value > 0.01);
      await _handler.loudnessEnhancer.setTargetGain(value * 10.0);
    }
    state = state.copyWith(bassBoost: value);
  }

  AndroidEqualizer get androidEqualizer => _handler.equalizer;

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _playingSub?.cancel();
    super.dispose();
  }
}

final playerControllerProvider =
    StateNotifierProvider<PlayerController, PlayerState>((ref) {
  return PlayerController(
    ref,
    ref.watch(audioHandlerProvider),
    ref.watch(audioStreamResolverProvider),
    ref.watch(ytMusicClientProvider),
    ref.watch(lyricsClientProvider),
    ref.watch(localDatabaseProvider),
  );
});
