import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/music_models.dart';

class LocalDatabase {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dir.path, 'anarel_music.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE downloads (
            id TEXT PRIMARY KEY,
            track_json TEXT NOT NULL,
            audio_path TEXT NOT NULL,
            artwork_path TEXT,
            file_size INTEGER DEFAULT 0,
            quality TEXT DEFAULT 'high',
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE liked_songs (
            id TEXT PRIMARY KEY,
            track_json TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE play_history (
            id TEXT PRIMARY KEY,
            track_json TEXT NOT NULL,
            play_count INTEGER DEFAULT 1,
            last_played INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE custom_playlists (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            description TEXT DEFAULT '',
            spotify_url TEXT,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE playlist_tracks (
            playlist_id TEXT NOT NULL,
            track_id TEXT NOT NULL,
            track_json TEXT NOT NULL,
            added_at INTEGER NOT NULL,
            PRIMARY KEY (playlist_id, track_id)
          )
        ''');
        await db.execute('''
          CREATE TABLE spotify_mappings (
            spotify_id TEXT PRIMARY KEY,
            video_id TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  // --- DOWNLOADS ---
  Future<void> saveDownload(
    MusicTrack track, {
    required String audioPath,
    String? artworkPath,
    required int fileSize,
    String quality = 'high',
  }) async {
    final db = await database;
    final enriched = track.copyWith(
      localAudioPath: audioPath,
      localArtworkPath: artworkPath,
      fileSizeBytes: fileSize,
    );
    await db.insert(
      'downloads',
      {
        'id': track.videoId ?? track.id,
        'track_json': enriched.toJsonString(),
        'audio_path': audioPath,
        'artwork_path': artworkPath,
        'file_size': fileSize,
        'quality': quality,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MusicTrack>> getDownloads() async {
    final db = await database;
    final rows = await db.query('downloads', orderBy: 'created_at DESC');
    final tracks = <MusicTrack>[];
    for (final row in rows) {
      final path = row['audio_path'] as String;
      if (File(path).existsSync()) {
        tracks.add(MusicTrack.fromJsonString(row['track_json'] as String));
      }
    }
    return tracks;
  }

  Future<MusicTrack?> getDownloadById(String id) async {
    final db = await database;
    final rows = await db.query('downloads', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final path = rows.first['audio_path'] as String;
    if (!File(path).existsSync()) return null;
    return MusicTrack.fromJsonString(rows.first['track_json'] as String);
  }

  Future<void> deleteDownload(String id) async {
    final db = await database;
    final rows = await db.query('downloads', where: 'id = ?', whereArgs: [id]);
    for (final row in rows) {
      final audioPath = row['audio_path'] as String?;
      final artPath = row['artwork_path'] as String?;
      if (audioPath != null && File(audioPath).existsSync()) {
        await File(audioPath).delete().catchError((_) => File(audioPath));
      }
      if (artPath != null && File(artPath).existsSync()) {
        await File(artPath).delete().catchError((_) => File(artPath));
      }
    }
    await db.delete('downloads', where: 'id = ?', whereArgs: [id]);
  }

  // --- LIKED SONGS ---
  Future<List<MusicTrack>> getLikedSongs() async {
    final db = await database;
    final rows = await db.query('liked_songs', orderBy: 'created_at DESC');
    return rows
        .map((r) => MusicTrack.fromJsonString(r['track_json'] as String))
        .toList();
  }

  Future<bool> toggleLike(MusicTrack track) async {
    final db = await database;
    final id = track.videoId ?? track.id;
    final existing =
        await db.query('liked_songs', where: 'id = ?', whereArgs: [id]);
    if (existing.isNotEmpty) {
      await db.delete('liked_songs', where: 'id = ?', whereArgs: [id]);
      return false;
    }
    await db.insert(
      'liked_songs',
      {
        'id': id,
        'track_json': track.toJsonString(),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  // --- HISTORY & SMART STATS ---
  Future<void> recordPlay(MusicTrack track) async {
    final db = await database;
    final id = track.videoId ?? track.id;
    final existing =
        await db.query('play_history', where: 'id = ?', whereArgs: [id]);
    final prevCount =
        existing.isNotEmpty ? (existing.first['play_count'] as int? ?? 0) : 0;
    await db.insert(
      'play_history',
      {
        'id': id,
        'track_json': track.toJsonString(),
        'play_count': prevCount + 1,
        'last_played': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MusicTrack>> getHistory({int limit = 60}) async {
    final db = await database;
    final rows = await db.query(
      'play_history',
      orderBy: 'last_played DESC',
      limit: limit,
    );
    return rows
        .map((r) => MusicTrack.fromJsonString(r['track_json'] as String))
        .toList();
  }

  Future<List<({MusicTrack track, int playCount})>> getMostPlayed({
    int limit = 25,
  }) async {
    final db = await database;
    final rows = await db.query(
      'play_history',
      orderBy: 'play_count DESC, last_played DESC',
      limit: limit,
    );
    return rows
        .map((r) => (
              track: MusicTrack.fromJsonString(r['track_json'] as String),
              playCount: (r['play_count'] as int? ?? 1),
            ))
        .toList();
  }

  Future<void> clearHistory() async {
    final db = await database;
    await db.delete('play_history');
  }

  // --- CUSTOM PLAYLISTS ---
  Future<List<CustomPlaylist>> getCustomPlaylists() async {
    final db = await database;
    final plRows = await db.query('custom_playlists', orderBy: 'created_at DESC');
    final result = <CustomPlaylist>[];
    for (final pl in plRows) {
      final plId = pl['id'] as String;
      final tRows = await db.query(
        'playlist_tracks',
        where: 'playlist_id = ?',
        whereArgs: [plId],
        orderBy: 'added_at ASC',
      );
      result.add(
        CustomPlaylist(
          id: plId,
          name: pl['name'] as String,
          description: (pl['description'] as String?) ?? '',
          spotifyUrl: pl['spotify_url'] as String?,
          tracks: tRows
              .map((r) => MusicTrack.fromJsonString(r['track_json'] as String))
              .toList(),
        ),
      );
    }
    return result;
  }

  Future<String> createPlaylist(
    String name, {
    String description = '',
    String? spotifyUrl,
    List<MusicTrack> initialTracks = const [],
  }) async {
    final db = await database;
    final id = 'pl_${DateTime.now().millisecondsSinceEpoch}';
    await db.insert('custom_playlists', {
      'id': id,
      'name': name,
      'description': description,
      'spotify_url': spotifyUrl,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    for (final t in initialTracks) {
      await addTrackToPlaylist(id, t);
    }
    return id;
  }

  Future<void> addTrackToPlaylist(String playlistId, MusicTrack track) async {
    final db = await database;
    await db.insert(
      'playlist_tracks',
      {
        'playlist_id': playlistId,
        'track_id': track.videoId ?? track.id,
        'track_json': track.toJsonString(),
        'added_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeTrackFromPlaylist(String playlistId, String trackId) async {
    final db = await database;
    await db.delete(
      'playlist_tracks',
      where: 'playlist_id = ? AND track_id = ?',
      whereArgs: [playlistId, trackId],
    );
  }

  Future<void> deletePlaylist(String playlistId) async {
    final db = await database;
    await db.delete('playlist_tracks',
        where: 'playlist_id = ?', whereArgs: [playlistId]);
    await db.delete('custom_playlists',
        where: 'id = ?', whereArgs: [playlistId]);
  }

  // --- SPOTIFY MAPPING CACHE ---
  Future<String?> getSpotifyMapping(String spotifyId) async {
    final db = await database;
    final rows = await db.query(
      'spotify_mappings',
      where: 'spotify_id = ?',
      whereArgs: [spotifyId],
    );
    if (rows.isEmpty) return null;
    return rows.first['video_id'] as String?;
  }

  Future<void> saveSpotifyMapping(String spotifyId, String videoId) async {
    final db = await database;
    await db.insert(
      'spotify_mappings',
      {
        'spotify_id': spotifyId,
        'video_id': videoId,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- BACKUP & RESTORE JSON ---
  Future<String> exportBackupJson() async {
    final liked = await getLikedSongs();
    final playlists = await getCustomPlaylists();
    final history = await getHistory(limit: 100);
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'AnarelMusic',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'likedSongs': liked.map((e) => e.toJson()).toList(),
      'playlists': playlists
          .map((pl) => {
                'name': pl.name,
                'description': pl.description,
                'spotifyUrl': pl.spotifyUrl,
                'tracks': pl.tracks.map((t) => t.toJson()).toList(),
              })
          .toList(),
      'history': history.map((e) => e.toJson()).toList(),
    });
  }

  Future<int> importBackupJson(String rawJson) async {
    final data = jsonDecode(rawJson) as Map<String, dynamic>;
    int imported = 0;
    for (final item in (data['likedSongs'] as List? ?? [])) {
      final track = MusicTrack.fromJson(item as Map<String, dynamic>);
      final db = await database;
      await db.insert(
        'liked_songs',
        {
          'id': track.videoId ?? track.id,
          'track_json': track.toJsonString(),
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      imported++;
    }
    for (final pl in (data['playlists'] as List? ?? [])) {
      final map = pl as Map<String, dynamic>;
      final tracks = (map['tracks'] as List? ?? [])
          .map((t) => MusicTrack.fromJson(t as Map<String, dynamic>))
          .toList();
      await createPlaylist(
        (map['name'] ?? 'Imported Playlist').toString(),
        description: (map['description'] ?? '').toString(),
        spotifyUrl: map['spotifyUrl'] as String?,
        initialTracks: tracks,
      );
      imported += tracks.length;
    }
    return imported;
  }
}

final localDatabaseProvider = Provider<LocalDatabase>((ref) => LocalDatabase());
