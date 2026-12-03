import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/music_models.dart';

/// Queries Android MediaStore natively via MainActivity MethodChannel
/// to scan local MP3 / FLAC / M4A / WAV files on the device.
class LocalAudioScanner {
  static const _channel = MethodChannel('com.anarel.music/local_audio');

  Future<List<MusicTrack>> scanDeviceMusic() async {
    // Request Android 13+ READ_MEDIA_AUDIO or legacy READ_EXTERNAL_STORAGE
    var status = await Permission.audio.status;
    if (!status.isGranted) {
      status = await Permission.audio.request();
    }
    if (!status.isGranted) {
      final storage = await Permission.storage.request();
      if (!storage.isGranted) {
        return [];
      }
    }

    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('scanLocalAudio');
      if (raw == null) return [];
      return raw.map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        final durSec = (map['durationSeconds'] as num?)?.toInt() ?? 0;
        return MusicTrack(
          id: (map['id'] ?? '').toString(),
          resultType: 'local',
          title: (map['title'] ?? 'Local Track').toString(),
          artist: (map['artist'] ?? 'Local Artist').toString(),
          album: (map['album'] ?? '').toString(),
          durationSeconds: durSec,
          durationText: formatDuration(Duration(seconds: durSec)),
          localAudioPath: (map['path'] ?? '').toString(),
          fileSizeBytes: (map['sizeBytes'] as num?)?.toInt(),
          subtitle: 'Local Device Audio',
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }
}

final localAudioScannerProvider =
    Provider<LocalAudioScanner>((ref) => LocalAudioScanner());
