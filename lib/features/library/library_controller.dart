import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/audio/local_audio_scanner.dart';
import '../../data/db/local_database.dart';
import '../../data/models/music_models.dart';

class LibraryState {
  final List<MusicTrack> likedSongs;
  final List<CustomPlaylist> playlists;
  final List<MusicTrack> history;
  final List<({MusicTrack track, int playCount})> mostPlayed;
  final List<MusicTrack> localDeviceTracks;
  final bool isScanningLocal;

  const LibraryState({
    this.likedSongs = const [],
    this.playlists = const [],
    this.history = const [],
    this.mostPlayed = const [],
    this.localDeviceTracks = const [],
    this.isScanningLocal = false,
  });

  bool isLiked(String? id) {
    if (id == null) return false;
    return likedSongs.any((t) => t.id == id || t.videoId == id);
  }

  LibraryState copyWith({
    List<MusicTrack>? likedSongs,
    List<CustomPlaylist>? playlists,
    List<MusicTrack>? history,
    List<({MusicTrack track, int playCount})>? mostPlayed,
    List<MusicTrack>? localDeviceTracks,
    bool? isScanningLocal,
  }) {
    return LibraryState(
      likedSongs: likedSongs ?? this.likedSongs,
      playlists: playlists ?? this.playlists,
      history: history ?? this.history,
      mostPlayed: mostPlayed ?? this.mostPlayed,
      localDeviceTracks: localDeviceTracks ?? this.localDeviceTracks,
      isScanningLocal: isScanningLocal ?? this.isScanningLocal,
    );
  }
}

class LibraryController extends StateNotifier<LibraryState> {
  final LocalDatabase _db;
  final LocalAudioScanner _scanner;

  LibraryController(this._db, this._scanner) : super(const LibraryState()) {
    refreshAll();
  }

  Future<void> refreshAll() async {
    final liked = await _db.getLikedSongs();
    final playlists = await _db.getCustomPlaylists();
    final history = await _db.getHistory();
    final mostPlayed = await _db.getMostPlayed();
    state = state.copyWith(
      likedSongs: liked,
      playlists: playlists,
      history: history,
      mostPlayed: mostPlayed,
    );
  }

  Future<void> toggleLike(MusicTrack track) async {
    await _db.toggleLike(track);
    await refreshAll();
  }

  Future<String> createPlaylist(
    String name, {
    String description = '',
    String? spotifyUrl,
    List<MusicTrack> initialTracks = const [],
  }) async {
    final id = await _db.createPlaylist(
      name,
      description: description,
      spotifyUrl: spotifyUrl,
      initialTracks: initialTracks,
    );
    await refreshAll();
    return id;
  }

  Future<void> addTrackToPlaylist(String playlistId, MusicTrack track) async {
    await _db.addTrackToPlaylist(playlistId, track);
    await refreshAll();
  }

  Future<void> removeTrackFromPlaylist(String playlistId, String trackId) async {
    await _db.removeTrackFromPlaylist(playlistId, trackId);
    await refreshAll();
  }

  Future<void> deletePlaylist(String playlistId) async {
    await _db.deletePlaylist(playlistId);
    await refreshAll();
  }

  Future<void> clearHistory() async {
    await _db.clearHistory();
    await refreshAll();
  }

  Future<void> scanLocalDeviceMusic() async {
    state = state.copyWith(isScanningLocal: true);
    final tracks = await _scanner.scanDeviceMusic();
    state = state.copyWith(
      localDeviceTracks: tracks,
      isScanningLocal: false,
    );
  }

  Future<String> exportBackupJson() => _db.exportBackupJson();

  Future<int> importBackupJson(String jsonStr) async {
    final count = await _db.importBackupJson(jsonStr);
    await refreshAll();
    return count;
  }
}

final libraryControllerProvider =
    StateNotifierProvider<LibraryController, LibraryState>((ref) {
  return LibraryController(
    ref.watch(localDatabaseProvider),
    ref.watch(localAudioScannerProvider),
  );
});
