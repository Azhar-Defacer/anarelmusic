import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/music_models.dart';
import 'ytmusic_client.dart';

/// Fetches synchronized LRC lyrics from LRCLIB (free, no key required) with
/// automatic fallback to YouTube Music plain lyrics.
class LyricsClient {
  final YTMusicClient _ytm;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 12),
      headers: {'User-Agent': 'AnarelMusic/1.0 (Flutter Android)'},
    ),
  );

  LyricsClient(this._ytm);

  Future<LyricsData?> fetchLyrics(MusicTrack track) async {
    // 1. Try LRCLIB for time-synced karaoke lyrics
    try {
      final cleanArtist = track.artist.split(',').first.trim();
      final res = await _dio.get(
        'https://lrclib.net/api/get',
        queryParameters: {
          'track_name': track.title,
          'artist_name': cleanArtist,
          if (track.durationSeconds > 0) 'duration': track.durationSeconds,
        },
        options: Options(validateStatus: (s) => s != null && s < 500),
      );

      if (res.statusCode == 200 && res.data is Map<String, dynamic>) {
        final data = res.data as Map<String, dynamic>;
        final syncedRaw = data['syncedLyrics'] as String?;
        final plainRaw = data['plainLyrics'] as String?;
        if (syncedRaw != null && syncedRaw.trim().isNotEmpty) {
          final lines = _parseLrc(syncedRaw);
          if (lines.isNotEmpty) {
            return LyricsData(
              plainLyrics: plainRaw ?? lines.map((l) => l.text).join('\n'),
              syncedLines: lines,
              source: 'Synced Lyrics · LRCLIB',
            );
          }
        }
        if (plainRaw != null && plainRaw.trim().isNotEmpty) {
          return LyricsData(
            plainLyrics: plainRaw,
            source: 'LRCLIB',
          );
        }
      }
    } catch (_) {}

    // 2. Fallback to YTMusic watch playlist lyrics
    if (track.videoId != null && track.videoId!.isNotEmpty) {
      try {
        final watch = await _ytm.getWatchPlaylist(track.videoId!);
        if (watch.plainLyrics != null && watch.plainLyrics!.trim().isNotEmpty) {
          return LyricsData(
            plainLyrics: watch.plainLyrics!,
            source: watch.lyricsSource ?? 'YouTube Music',
          );
        }
      } catch (_) {}
    }

    return null;
  }

  List<SyncedLyricLine> _parseLrc(String raw) {
    final reg = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\](.*)');
    final out = <SyncedLyricLine>[];
    for (final line in raw.split('\n')) {
      final m = reg.firstMatch(line.trim());
      if (m == null) continue;
      final min = int.tryParse(m.group(1) ?? '0') ?? 0;
      final secDouble = double.tryParse(m.group(2) ?? '0') ?? 0;
      final ms = (min * 60 * 1000 + (secDouble * 1000)).round();
      final text = (m.group(3) ?? '').trim();
      if (text.isNotEmpty) {
        out.add(SyncedLyricLine(
          timestamp: Duration(milliseconds: ms),
          text: text,
        ));
      }
    }
    out.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return out;
  }
}

final lyricsClientProvider = Provider<LyricsClient>(
  (ref) => LyricsClient(ref.watch(ytMusicClientProvider)),
);
