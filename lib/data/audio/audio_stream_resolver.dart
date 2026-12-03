import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class ResolvedAudioStream {
  final Uri url;
  final int bitrateKbps;
  final String extension;
  final int? sizeBytes;

  const ResolvedAudioStream({
    required this.url,
    required this.bitrateKbps,
    required this.extension,
    this.sizeBytes,
  });
}

/// Extracts direct audio-only streams from YouTube via youtube_explode_dart
/// with quality selection (high / medium / low) and short-term URL caching.
class AudioStreamResolver {
  final YoutubeExplode _yt = YoutubeExplode();
  final Map<String, ({DateTime ts, ResolvedAudioStream stream})> _cache = {};

  Future<ResolvedAudioStream> resolve(
    String videoId, {
    String quality = 'high',
  }) async {
    final key = '${videoId}_$quality';
    final cached = _cache[key];
    if (cached != null &&
        DateTime.now().difference(cached.ts) < const Duration(hours: 2)) {
      return cached.stream;
    }

    final manifest = await _yt.videos.streamsClient.getManifest(videoId);
    final audioStreams = manifest.audioOnly.toList()
      ..sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));

    if (audioStreams.isEmpty) {
      throw Exception('Audio stream tidak tersedia untuk video ini.');
    }

    AudioOnlyStreamInfo chosen;
    if (quality == 'low') {
      chosen = audioStreams.first;
    } else if (quality == 'medium') {
      chosen = audioStreams[audioStreams.length ~/ 2];
    } else {
      // Prefer highest bitrate MP4/M4A for best Android compatibility, else highest overall
      final mp4s = audioStreams
          .where((s) => s.container.name.toLowerCase() == 'mp4')
          .toList();
      chosen = mp4s.isNotEmpty ? mp4s.last : audioStreams.last;
    }

    final ext = chosen.container.name.toLowerCase() == 'mp4' ? 'm4a' : 'webm';
    final resolved = ResolvedAudioStream(
      url: chosen.url,
      bitrateKbps: chosen.bitrate.kiloBitsPerSecond.round(),
      extension: ext,
      sizeBytes: chosen.size.totalBytes,
    );
    _cache[key] = (ts: DateTime.now(), stream: resolved);
    return resolved;
  }

  void dispose() {
    _yt.close();
  }
}

final audioStreamResolverProvider = Provider<AudioStreamResolver>((ref) {
  final resolver = AudioStreamResolver();
  ref.onDispose(resolver.dispose);
  return resolver;
});
