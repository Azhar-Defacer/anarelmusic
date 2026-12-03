import 'dart:convert';

class MusicTrack {
  final String id; // videoId, browseId, or local_id
  final String? videoId;
  final String? browseId;
  final String? playlistId;
  final String resultType; // song, video, album, artist, playlist, local
  final String title;
  final String artist;
  final String? artistId;
  final String? album;
  final String? albumId;
  final String? durationText;
  final int durationSeconds;
  final String thumbnailUrl;
  final String? subtitle;
  final bool isExplicit;
  final String? localAudioPath;
  final String? localArtworkPath;
  final int? fileSizeBytes;
  final String? spotifyId;

  const MusicTrack({
    required this.id,
    this.videoId,
    this.browseId,
    this.playlistId,
    this.resultType = 'song',
    required this.title,
    required this.artist,
    this.artistId,
    this.album,
    this.albumId,
    this.durationText,
    this.durationSeconds = 0,
    this.thumbnailUrl = '',
    this.subtitle,
    this.isExplicit = false,
    this.localAudioPath,
    this.localArtworkPath,
    this.fileSizeBytes,
    this.spotifyId,
  });

  bool get isPlayable =>
      (videoId != null && videoId!.isNotEmpty) ||
      (localAudioPath != null && localAudioPath!.isNotEmpty);

  bool get isOfflineAvailable =>
      localAudioPath != null && localAudioPath!.isNotEmpty;

  MusicTrack copyWith({
    String? id,
    String? videoId,
    String? browseId,
    String? playlistId,
    String? resultType,
    String? title,
    String? artist,
    String? artistId,
    String? album,
    String? albumId,
    String? durationText,
    int? durationSeconds,
    String? thumbnailUrl,
    String? subtitle,
    bool? isExplicit,
    String? localAudioPath,
    String? localArtworkPath,
    int? fileSizeBytes,
    String? spotifyId,
  }) {
    return MusicTrack(
      id: id ?? this.id,
      videoId: videoId ?? this.videoId,
      browseId: browseId ?? this.browseId,
      playlistId: playlistId ?? this.playlistId,
      resultType: resultType ?? this.resultType,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      artistId: artistId ?? this.artistId,
      album: album ?? this.album,
      albumId: albumId ?? this.albumId,
      durationText: durationText ?? this.durationText,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      subtitle: subtitle ?? this.subtitle,
      isExplicit: isExplicit ?? this.isExplicit,
      localAudioPath: localAudioPath ?? this.localAudioPath,
      localArtworkPath: localArtworkPath ?? this.localArtworkPath,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      spotifyId: spotifyId ?? this.spotifyId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'videoId': videoId,
        'browseId': browseId,
        'playlistId': playlistId,
        'resultType': resultType,
        'title': title,
        'artist': artist,
        'artistId': artistId,
        'album': album,
        'albumId': albumId,
        'durationText': durationText,
        'durationSeconds': durationSeconds,
        'thumbnailUrl': thumbnailUrl,
        'subtitle': subtitle,
        'isExplicit': isExplicit,
        'localAudioPath': localAudioPath,
        'localArtworkPath': localArtworkPath,
        'fileSizeBytes': fileSizeBytes,
        'spotifyId': spotifyId,
      };

  factory MusicTrack.fromJson(Map<String, dynamic> json) => MusicTrack(
        id: (json['id'] ?? json['videoId'] ?? json['browseId'] ?? '').toString(),
        videoId: json['videoId'] as String?,
        browseId: json['browseId'] as String?,
        playlistId: json['playlistId'] as String?,
        resultType: (json['resultType'] ?? 'song').toString(),
        title: (json['title'] ?? 'Unknown Track').toString(),
        artist: (json['artist'] ?? 'Unknown Artist').toString(),
        artistId: json['artistId'] as String?,
        album: json['album'] as String?,
        albumId: json['albumId'] as String?,
        durationText: json['durationText'] as String?,
        durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
        thumbnailUrl: (json['thumbnailUrl'] ?? '').toString(),
        subtitle: json['subtitle'] as String?,
        isExplicit: json['isExplicit'] == true,
        localAudioPath: json['localAudioPath'] as String?,
        localArtworkPath: json['localArtworkPath'] as String?,
        fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt(),
        spotifyId: json['spotifyId'] as String?,
      );

  String toJsonString() => jsonEncode(toJson());
  factory MusicTrack.fromJsonString(String raw) =>
      MusicTrack.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

class HomeSection {
  final String title;
  final List<MusicTrack> contents;
  const HomeSection({required this.title, required this.contents});
}

class BrowseDetail {
  final String type; // album, playlist, artist
  final String browseId;
  final String title;
  final String subtitle;
  final String secondSubtitle;
  final String description;
  final String thumbnailUrl;
  final List<MusicTrack> tracks;
  final List<HomeSection> sections;

  const BrowseDetail({
    required this.type,
    required this.browseId,
    required this.title,
    this.subtitle = '',
    this.secondSubtitle = '',
    this.description = '',
    this.thumbnailUrl = '',
    this.tracks = const [],
    this.sections = const [],
  });
}

class SyncedLyricLine {
  final Duration timestamp;
  final String text;
  const SyncedLyricLine({required this.timestamp, required this.text});
}

class LyricsData {
  final String plainLyrics;
  final List<SyncedLyricLine> syncedLines;
  final String source;

  const LyricsData({
    required this.plainLyrics,
    this.syncedLines = const [],
    this.source = '',
  });

  bool get hasSynced => syncedLines.isNotEmpty;
}

class MoodCategory {
  final String title;
  final String params;
  final int? color;
  const MoodCategory({required this.title, required this.params, this.color});
}

class CustomPlaylist {
  final String id;
  final String name;
  final String description;
  final List<MusicTrack> tracks;
  final String? spotifyUrl;

  const CustomPlaylist({
    required this.id,
    required this.name,
    this.description = '',
    this.tracks = const [],
    this.spotifyUrl,
  });
}

enum DownloadStatus { queued, downloading, completed, failed, paused }

class DownloadTask {
  final MusicTrack track;
  final DownloadStatus status;
  final double progress; // 0.0 to 1.0
  final String quality;
  final String? error;

  const DownloadTask({
    required this.track,
    required this.status,
    this.progress = 0.0,
    this.quality = 'high',
    this.error,
  });

  DownloadTask copyWith({
    MusicTrack? track,
    DownloadStatus? status,
    double? progress,
    String? quality,
    String? error,
  }) {
    return DownloadTask(
      track: track ?? this.track,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      quality: quality ?? this.quality,
      error: error ?? this.error,
    );
  }
}

String formatDuration(Duration d) {
  final totalSeconds = d.inSeconds;
  if (totalSeconds <= 0) return '0:00';
  final m = totalSeconds ~/ 60;
  final s = totalSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
