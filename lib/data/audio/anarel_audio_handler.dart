import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import '../models/music_models.dart';

/// Native background AudioHandler using `just_audio` + `audio_service`
/// with AndroidEqualizer & AndroidLoudnessEnhancer pipeline built in.
class AnarelAudioHandler extends BaseAudioHandler with SeekHandler {
  late final AndroidEqualizer equalizer;
  late final AndroidLoudnessEnhancer loudnessEnhancer;
  late final AudioPlayer player;

  VoidCallback? onSkipNextCallback;
  VoidCallback? onSkipPreviousCallback;
  VoidCallback? onTrackCompletedCallback;

  AnarelAudioHandler() {
    equalizer = AndroidEqualizer();
    loudnessEnhancer = AndroidLoudnessEnhancer();

    if (Platform.isAndroid) {
      player = AudioPlayer(
        audioPipeline: AudioPipeline(
          androidAudioEffects: [
            loudnessEnhancer,
            equalizer,
          ],
        ),
      );
    } else {
      player = AudioPlayer();
    }

    _initSession();
    _pipeEvents();
  }

  Future<void> _initSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  void _pipeEvents() {
    player.playbackEventStream.listen((event) {
      final playing = player.playing;
      playbackState.add(
        playbackState.value.copyWith(
          controls: [
            MediaControl.skipToPrevious,
            if (playing) MediaControl.pause else MediaControl.play,
            MediaControl.skipToNext,
          ],
          systemActions: const {
            MediaAction.seek,
            MediaAction.seekForward,
            MediaAction.seekBackward,
          },
          androidCompactActionIndices: const [0, 1, 2],
          processingState: const {
            ProcessingState.idle: AudioProcessingState.idle,
            ProcessingState.loading: AudioProcessingState.loading,
            ProcessingState.buffering: AudioProcessingState.buffering,
            ProcessingState.ready: AudioProcessingState.ready,
            ProcessingState.completed: AudioProcessingState.completed,
          }[player.processingState]!,
          playing: playing,
          updatePosition: player.position,
          bufferedPosition: player.bufferedPosition,
          speed: player.speed,
        ),
      );
    });

    player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        onTrackCompletedCallback?.call();
      }
    });
  }

  Future<void> loadTrackSource({
    required MusicTrack track,
    required AudioSource source,
  }) async {
    mediaItem.add(
      MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist,
        album: track.album ?? 'AnarelMusic',
        duration: track.durationSeconds > 0
            ? Duration(seconds: track.durationSeconds)
            : null,
        artUri: track.localArtworkPath != null &&
                File(track.localArtworkPath!).existsSync()
            ? Uri.file(track.localArtworkPath!)
            : (track.thumbnailUrl.isNotEmpty
                ? Uri.tryParse(track.thumbnailUrl)
                : null),
      ),
    );
    await player.setAudioSource(source);
    await player.play();
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() => player.stop();

  @override
  Future<void> skipToNext() async {
    onSkipNextCallback?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    onSkipPreviousCallback?.call();
  }
}

typedef VoidCallback = void Function();
