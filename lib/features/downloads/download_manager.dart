import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/audio/audio_stream_resolver.dart';
import '../../data/db/local_database.dart';
import '../../data/models/music_models.dart';

class DownloadState {
  final List<MusicTrack> downloadedTracks;
  final Map<String, DownloadTask> activeTasks;
  final int totalBytes;

  const DownloadState({
    this.downloadedTracks = const [],
    this.activeTasks = const {},
    this.totalBytes = 0,
  });

  bool isDownloaded(String? id) {
    if (id == null) return false;
    return downloadedTracks.any((t) => t.id == id || t.videoId == id);
  }

  DownloadTask? taskFor(String? id) => id == null ? null : activeTasks[id];

  DownloadState copyWith({
    List<MusicTrack>? downloadedTracks,
    Map<String, DownloadTask>? activeTasks,
    int? totalBytes,
  }) {
    return DownloadState(
      downloadedTracks: downloadedTracks ?? this.downloadedTracks,
      activeTasks: activeTasks ?? this.activeTasks,
      totalBytes: totalBytes ?? this.totalBytes,
    );
  }
}

class DownloadManager extends StateNotifier<DownloadState> {
  final Ref _ref;
  final LocalDatabase _db;
  final AudioStreamResolver _resolver;
  final Dio _dio = Dio();
  final Map<String, CancelToken> _cancelTokens = {};

  DownloadManager(this._ref, this._db, this._resolver)
      : super(const DownloadState()) {
    refreshDownloads();
  }

  Future<void> refreshDownloads() async {
    final list = await _db.getDownloads();
    int total = 0;
    for (final t in list) {
      total += t.fileSizeBytes ?? 0;
    }
    state = state.copyWith(downloadedTracks: list, totalBytes: total);
  }

  Future<void> downloadTrack(MusicTrack track) async {
    final vid = track.videoId;
    if (vid == null || vid.isEmpty) return;
    if (state.isDownloaded(vid) || state.activeTasks.containsKey(vid)) return;

    final settings = _ref.read(glassSettingsProvider);
    if (settings.wifiOnlyDownload) {
      final conn = await Connectivity().checkConnectivity();
      if (!conn.contains(ConnectivityResult.wifi)) {
        state = state.copyWith(
          activeTasks: {
            ...state.activeTasks,
            vid: DownloadTask(
              track: track,
              status: DownloadStatus.failed,
              error: 'Download hanya diizinkan via Wi-Fi (ubah di Settings).',
            ),
          },
        );
        return;
      }
    }

    final cancelToken = CancelToken();
    _cancelTokens[vid] = cancelToken;

    state = state.copyWith(
      activeTasks: {
        ...state.activeTasks,
        vid: DownloadTask(
          track: track,
          status: DownloadStatus.downloading,
          progress: 0.02,
          quality: settings.downloadQuality,
        ),
      },
    );

    try {
      final resolved = await _resolver.resolve(
        vid,
        quality: settings.downloadQuality,
      );

      final baseDir = await getApplicationDocumentsDirectory();
      final musicDir = Directory(p.join(baseDir.path, 'offline_music'));
      final artDir = Directory(p.join(baseDir.path, 'offline_artwork'));
      if (!musicDir.existsSync()) musicDir.createSync(recursive: true);
      if (!artDir.existsSync()) artDir.createSync(recursive: true);

      final audioPath = p.join(musicDir.path, '$vid.${resolved.extension}');
      await _dio.download(
        resolved.url.toString(),
        audioPath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final pct = (received / total).clamp(0.0, 0.98);
            final current = state.activeTasks[vid];
            if (current != null) {
              state = state.copyWith(
                activeTasks: {
                  ...state.activeTasks,
                  vid: current.copyWith(progress: pct),
                },
              );
            }
          }
        },
      );

      String? localArtPath;
      if (track.thumbnailUrl.isNotEmpty) {
        try {
          final artFile = p.join(artDir.path, '$vid.jpg');
          await _dio.download(track.thumbnailUrl, artFile);
          localArtPath = artFile;
        } catch (_) {}
      }

      final fileSize = File(audioPath).lengthSync();
      await _db.saveDownload(
        track,
        audioPath: audioPath,
        artworkPath: localArtPath,
        fileSize: fileSize,
        quality: settings.downloadQuality,
      );

      final nextTasks = Map<String, DownloadTask>.from(state.activeTasks)
        ..remove(vid);
      _cancelTokens.remove(vid);
      state = state.copyWith(activeTasks: nextTasks);
      await refreshDownloads();
    } catch (e) {
      _cancelTokens.remove(vid);
      if (CancelToken.isCancel(e is DioException ? e : DioException(requestOptions: RequestOptions()))) {
        final nextTasks = Map<String, DownloadTask>.from(state.activeTasks)
          ..remove(vid);
        state = state.copyWith(activeTasks: nextTasks);
      } else {
        state = state.copyWith(
          activeTasks: {
            ...state.activeTasks,
            vid: DownloadTask(
              track: track,
              status: DownloadStatus.failed,
              error: e.toString(),
            ),
          },
        );
      }
    }
  }

  Future<void> downloadBatch(List<MusicTrack> tracks) async {
    for (final t in tracks) {
      if (t.videoId != null && !state.isDownloaded(t.videoId)) {
        await downloadTrack(t);
      }
    }
  }

  void cancelDownload(String videoId) {
    _cancelTokens[videoId]?.cancel();
    _cancelTokens.remove(videoId);
    final next = Map<String, DownloadTask>.from(state.activeTasks)
      ..remove(videoId);
    state = state.copyWith(activeTasks: next);
  }

  Future<void> deleteDownload(String videoId) async {
    await _db.deleteDownload(videoId);
    await refreshDownloads();
  }

  Future<void> clearAllDownloads() async {
    for (final t in state.downloadedTracks) {
      await _db.deleteDownload(t.videoId ?? t.id);
    }
    await refreshDownloads();
  }
}

final downloadManagerProvider =
    StateNotifierProvider<DownloadManager, DownloadState>((ref) {
  return DownloadManager(
    ref,
    ref.watch(localDatabaseProvider),
    ref.watch(audioStreamResolverProvider),
  );
});
