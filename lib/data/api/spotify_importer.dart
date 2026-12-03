import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../db/local_database.dart';
import '../models/music_models.dart';
import 'ytmusic_client.dart';

class SpotifyImportedPlaylist {
  final String name;
  final String coverUrl;
  final String sourceUrl;
  final List<MusicTrack> tracks;

  const SpotifyImportedPlaylist({
    required this.name,
    required this.coverUrl,
    required this.sourceUrl,
    required this.tracks,
  });
}

/// Zero-Login Spotify Public Link Importer + Smart YTMusic Track Matcher.
/// Works without Spotify Premium or Client Secret by reading Spotify's public
/// embed metadata (`open.spotify.com/embed/...`) and matching each track to
/// YouTube Music for full audio playback & offline download!
class SpotifyImporter {
  final YTMusicClient _ytm;
  final LocalDatabase _db;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
      },
    ),
  );

  SpotifyImporter(this._ytm, this._db);

  /// Extracts `(type, id)` from any `open.spotify.com/playlist|album|track/...` URL.
  ({String type, String id})? parseSpotifyUrl(String input) {
    final reg = RegExp(
      r'open\.spotify\.com/(?:intl-[a-z]+/)?(playlist|album|track)/([a-zA-Z0-9]+)',
    );
    final match = reg.firstMatch(input.trim());
    if (match == null) return null;
    return (type: match.group(1)!, id: match.group(2)!);
  }

  /// Imports a public Spotify playlist, album, or track and matches tracks to YTMusic.
  Future<SpotifyImportedPlaylist> importFromUrl(
    String url, {
    void Function(int matched, int total)? onProgress,
  }) async {
    final parsed = parseSpotifyUrl(url);
    if (parsed == null) {
      throw Exception(
        'Link Spotify tidak valid. Gunakan link open.spotify.com/playlist, album, atau track.',
      );
    }

    final embedUrl = 'https://open.spotify.com/embed/${parsed.type}/${parsed.id}';
    final res = await _dio.get<String>(embedUrl);
    final html = res.data ?? '';

    final nextDataMatch = RegExp(
      r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>',
      dotAll: true,
    ).firstMatch(html);

    if (nextDataMatch == null) {
      throw Exception('Gagal membaca metadata publik Spotify. Pastikan playlist bersifat Publik.');
    }

    final jsonMap = jsonDecode(nextDataMatch.group(1)!) as Map<String, dynamic>;
    final entity = jsonMap['props']?['pageProps']?['state']?['data']?['entity']
        as Map<String, dynamic>?;

    if (entity == null) {
      throw Exception('Data Spotify tidak ditemukan.');
    }

    final name = (entity['name'] ?? entity['title'] ?? 'Spotify Import').toString();
    final visualSources = entity['visualIdentity']?['image'] as List? ??
        entity['coverArt']?['sources'] as List? ??
        [];
    final coverUrl = visualSources.isNotEmpty
        ? (visualSources.first['url'] ?? '').toString()
        : '';

    final rawTracks = <({String id, String title, String artist, int durationSec})>[];

    if (parsed.type == 'track') {
      final artistsList = (entity['artists'] as List? ?? [])
          .map((a) => (a['name'] ?? '').toString())
          .where((s) => s.isNotEmpty)
          .join(', ');
      rawTracks.add((
        id: parsed.id,
        title: name,
        artist: artistsList.isNotEmpty
            ? artistsList
            : (entity['subtitle'] ?? 'Unknown Artist').toString(),
        durationSec: ((entity['duration'] as num?)?.toInt() ?? 0) ~/ 1000,
      ));
    } else {
      final trackList = entity['trackList'] as List? ?? [];
      for (final t in trackList) {
        final uri = (t['uri'] ?? '').toString();
        final spId = uri.split(':').last;
        final title = (t['title'] ?? '').toString();
        final subtitle = (t['subtitle'] ?? '').toString();
        final durSec = ((t['duration'] as num?)?.toInt() ?? 0) ~/ 1000;
        if (title.isNotEmpty) {
          rawTracks.add((
            id: spId,
            title: title,
            artist: subtitle.isNotEmpty ? subtitle : 'Spotify Artist',
            durationSec: durSec,
          ));
        }
      }
    }

    final matchedTracks = <MusicTrack>[];
    for (int i = 0; i < rawTracks.length; i++) {
      final item = rawTracks[i];
      final matched = await matchToYTMusic(
        spotifyId: item.id,
        title: item.title,
        artist: item.artist,
        durationSeconds: item.durationSec,
        fallbackCover: coverUrl,
      );
      if (matched != null) {
        matchedTracks.add(matched);
      }
      onProgress?.call(i + 1, rawTracks.length);
    }

    return SpotifyImportedPlaylist(
      name: name,
      coverUrl: coverUrl,
      sourceUrl: url,
      tracks: matchedTracks,
    );
  }

  /// Smart Track Matcher: Checks SQLite cache first, then searches YTMusic songs
  /// and picks the closest match by artist + title + duration tolerance.
  Future<MusicTrack?> matchToYTMusic({
    required String spotifyId,
    required String title,
    required String artist,
    required int durationSeconds,
    String fallbackCover = '',
  }) async {
    final cachedVideoId = await _db.getSpotifyMapping(spotifyId);
    if (cachedVideoId != null) {
      return MusicTrack(
        id: cachedVideoId,
        videoId: cachedVideoId,
        title: title,
        artist: artist,
        durationSeconds: durationSeconds,
        durationText: durationSeconds > 0
            ? formatDuration(Duration(seconds: durationSeconds))
            : null,
        thumbnailUrl: fallbackCover,
        spotifyId: spotifyId,
      );
    }

    try {
      final cleanArtist = artist.split(',').first.trim();
      final results = await _ytm.search('$title $cleanArtist', filter: 'songs');
      final playable = results.where((r) => r.videoId != null).toList();
      if (playable.isEmpty) return null;

      MusicTrack best = playable.first;
      int bestScore = -9999;

      for (final cand in playable.take(6)) {
        int score = 0;
        final ct = cand.title.toLowerCase();
        final ca = cand.artist.toLowerCase();
        final qt = title.toLowerCase();
        final qa = cleanArtist.toLowerCase();

        if (ct.contains(qt) || qt.contains(ct)) score += 30;
        if (ca.contains(qa) || qa.contains(ca)) score += 25;
        if (!qt.contains('live') && ct.contains('live')) score -= 20;
        if (!qt.contains('remix') && ct.contains('remix')) score -= 20;
        if (!qt.contains('cover') && ct.contains('cover')) score -= 25;
        if (durationSeconds > 0 && cand.durationSeconds > 0) {
          final diff = (cand.durationSeconds - durationSeconds).abs();
          if (diff <= 5) {
            score += 25;
          } else if (diff <= 15) {
            score += 10;
          } else {
            score -= 15;
          }
        }
        if (score > bestScore) {
          bestScore = score;
          best = cand;
        }
      }

      if (best.videoId != null) {
        await _db.saveSpotifyMapping(spotifyId, best.videoId!);
      }
      return best.copyWith(
        spotifyId: spotifyId,
        thumbnailUrl: best.thumbnailUrl.isNotEmpty ? best.thumbnailUrl : fallbackCover,
      );
    } catch (_) {
      return null;
    }
  }
}

final spotifyImporterProvider = Provider<SpotifyImporter>((ref) {
  return SpotifyImporter(
    ref.watch(ytMusicClientProvider),
    ref.watch(localDatabaseProvider),
  );
});
