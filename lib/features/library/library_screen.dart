import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/liquid_glass/ambient_mesh_background.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/widgets/track_tile.dart';
import '../../data/api/spotify_importer.dart';
import '../../data/models/music_models.dart';
import '../downloads/download_manager.dart';
import '../player/player_controller.dart';
import 'library_controller.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  int _tab = 0; // 0 = Offline Downloads, 1 = Local HP, 2 = Playlists, 3 = Liked & Stats

  Future<void> _showCreatePlaylistDialog() async {
    final nameCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Playlist Baru'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(hintText: 'Nama playlist...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isNotEmpty) {
                final curr = ref.read(playerControllerProvider).currentTrack;
                await ref
                    .read(libraryControllerProvider.notifier)
                    .createPlaylist(
                      name,
                      description: 'Custom Playlist',
                      initialTracks: curr != null ? [curr] : [],
                    );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Buat'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSpotifyImportDialog() async {
    final urlCtrl = TextEditingController();
    String status = '';
    bool busy = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Import Spotify Playlist / Album'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Paste link publik open.spotify.com/playlist/... atau album/... (tidak perlu login atau Premium!).',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlCtrl,
                    enabled: !busy,
                    decoration: const InputDecoration(
                      hintText: 'https://open.spotify.com/playlist/...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (status.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(status, style: const TextStyle(fontSize: 12)),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: const Text('Tutup'),
                ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final url = urlCtrl.text.trim();
                          if (url.isEmpty) return;
                          setDialogState(() {
                            busy = true;
                            status = 'Membaca playlist Spotify...';
                          });
                          try {
                            final imported = await ref
                                .read(spotifyImporterProvider)
                                .importFromUrl(
                                  url,
                                  onProgress: (m, total) {
                                    setDialogState(() {
                                      status =
                                          'Mencocokkan lagu ke YTMusic ($m/$total)...';
                                    });
                                  },
                                );
                            await ref
                                .read(libraryControllerProvider.notifier)
                                .createPlaylist(
                                  imported.name,
                                  description:
                                      'Spotify Import · ${imported.tracks.length} lagu',
                                  spotifyUrl: imported.sourceUrl,
                                  initialTracks: imported.tracks,
                                );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Impor "${imported.name}" selesai (${imported.tracks.length} lagu)!',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() {
                              busy = false;
                              status = 'Gagal: $e';
                            });
                          }
                        },
                  child: const Text('Import'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _exportBackup() async {
    final json =
        await ref.read(libraryControllerProvider.notifier).exportBackupJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Backup JSON Library disalin ke Clipboard!'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dlState = ref.watch(downloadManagerProvider);
    final libState = ref.watch(libraryControllerProvider);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Library',
                      style:
                          TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.podcasts_rounded,
                          color: Color(0xFF1DB954)),
                      tooltip: 'Import Spotify Link',
                      onPressed: _showSpotifyImportDialog,
                    ),
                    IconButton(
                      icon: const Icon(Icons.backup_rounded),
                      tooltip: 'Backup Library JSON',
                      onPressed: _exportBackup,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _TabPill(
                        label: 'Offline (${dlState.downloadedTracks.length})',
                        active: _tab == 0,
                        onTap: () => setState(() => _tab = 0),
                      ),
                      const SizedBox(width: 8),
                      _TabPill(
                        label: 'Local HP (${libState.localDeviceTracks.length})',
                        active: _tab == 1,
                        onTap: () => setState(() => _tab = 1),
                      ),
                      const SizedBox(width: 8),
                      _TabPill(
                        label: 'Playlists (${libState.playlists.length})',
                        active: _tab == 2,
                        onTap: () => setState(() => _tab = 2),
                      ),
                      const SizedBox(width: 8),
                      _TabPill(
                        label: 'Liked & Stats',
                        active: _tab == 3,
                        onTap: () => setState(() => _tab = 3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // TAB 0: OFFLINE DOWNLOADS
        if (_tab == 0)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 175),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                LiquidGlassSurface(
                  borderRadius: BorderRadius.circular(22),
                  style: LiquidGlassStyle.standard,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.offline_pin_rounded,
                          color: Colors.greenAccent, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${dlState.downloadedTracks.length} Lagu Offline',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              'Penyimpanan terpakai: ${formatBytes(dlState.totalBytes)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (dlState.downloadedTracks.isNotEmpty)
                        LiquidGlassButton(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          onTap: () => ref
                              .read(playerControllerProvider.notifier)
                              .playTrack(
                                dlState.downloadedTracks.first,
                                customQueue: dlState.downloadedTracks,
                              ),
                          child: const Text(
                            'Play All',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Active Download Queue
                if (dlState.activeTasks.isNotEmpty) ...[
                  const Text(
                    'Sedang Mengunduh',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  ...dlState.activeTasks.values.map((task) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: LiquidGlassSurface(
                        borderRadius: BorderRadius.circular(18),
                        style: LiquidGlassStyle.subtle,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    task.track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () => ref
                                      .read(downloadManagerProvider.notifier)
                                      .cancelDownload(
                                          task.track.videoId ?? task.track.id),
                                ),
                              ],
                            ),
                            LinearProgressIndicator(value: task.progress),
                            if (task.error != null)
                              Text(
                                task.error!,
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.redAccent),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                ],
                if (dlState.downloadedTracks.isEmpty)
                  LiquidGlassSurface(
                    borderRadius: BorderRadius.circular(20),
                    padding: const EdgeInsets.all(22),
                    child: const Text(
                      'Belum ada lagu yang diunduh. Tekan ikon download di lagu mana saja untuk memutar secara offline tanpa kuota.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  )
                else
                  ...dlState.downloadedTracks.map(
                    (t) => TrackTile(
                      track: t,
                      contextQueue: dlState.downloadedTracks,
                      trailingExtra: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 19, color: Colors.white54),
                        onPressed: () => ref
                            .read(downloadManagerProvider.notifier)
                            .deleteDownload(t.videoId ?? t.id),
                      ),
                    ),
                  ),
              ]),
            ),
          )

        // TAB 1: LOCAL DEVICE MUSIC SCANNER
        else if (_tab == 1)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 175),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                LiquidGlassSurface(
                  borderRadius: BorderRadius.circular(22),
                  style: LiquidGlassStyle.standard,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.folder_special_rounded, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Musik Lokal HP',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                            Text(
                              '${libState.localDeviceTracks.length} file MP3/FLAC/M4A ditemukan',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                      LiquidGlassButton(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        onTap: libState.isScanningLocal
                            ? null
                            : () => ref
                                .read(libraryControllerProvider.notifier)
                                .scanLocalDeviceMusic(),
                        child: Text(
                          libState.isScanningLocal ? 'Scanning...' : 'Scan HP',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ...libState.localDeviceTracks.map(
                  (t) => TrackTile(
                    track: t,
                    contextQueue: libState.localDeviceTracks,
                  ),
                ),
              ]),
            ),
          )

        // TAB 2: CUSTOM & SPOTIFY PLAYLISTS
        else if (_tab == 2)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 175),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  children: [
                    Expanded(
                      child: LiquidGlassButton(
                        onTap: _showCreatePlaylistDialog,
                        child: const Center(
                          child: Text(
                            '+ Playlist Baru',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LiquidGlassButton(
                        chromatic: true,
                        onTap: _showSpotifyImportDialog,
                        child: const Center(
                          child: Text(
                            'Import Spotify',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (libState.playlists.isEmpty)
                  LiquidGlassSurface(
                    borderRadius: BorderRadius.circular(20),
                    padding: const EdgeInsets.all(22),
                    child: const Text(
                      'Belum ada playlist. Buat playlist baru atau impor langsung dari link Spotify!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  )
                else
                  ...libState.playlists.map((pl) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  _CustomPlaylistDetailScreen(playlistId: pl.id),
                            ),
                          );
                        },
                        child: LiquidGlassSurface(
                          borderRadius: BorderRadius.circular(20),
                          style: LiquidGlassStyle.standard,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: pl.spotifyUrl != null
                                      ? const Color(0xFF1DB954).withOpacity(0.25)
                                      : Colors.white.withOpacity(0.1),
                                ),
                                child: Icon(
                                  pl.spotifyUrl != null
                                      ? Icons.podcasts_rounded
                                      : Icons.queue_music_rounded,
                                  color: pl.spotifyUrl != null
                                      ? const Color(0xFF1DB954)
                                      : Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      pl.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      '${pl.tracks.length} lagu · ${pl.description}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.white60,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline_rounded,
                                    size: 20, color: Colors.white54),
                                onPressed: () => ref
                                    .read(libraryControllerProvider.notifier)
                                    .deletePlaylist(pl.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ]),
            ),
          )

        // TAB 3: LIKED SONGS, MOST PLAYED (SMART PLAYLIST) & HISTORY
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 175),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(
                  'Liked Songs (${libState.likedSongs.length})',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (libState.likedSongs.isEmpty)
                  const Text('Belum ada lagu yang disukai.',
                      style: TextStyle(color: Colors.white60))
                else
                  ...libState.likedSongs.map(
                    (t) => TrackTile(track: t, contextQueue: libState.likedSongs),
                  ),
                const SizedBox(height: 16),
                Text(
                  'Most Played · Smart Stats (${libState.mostPlayed.length})',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ...libState.mostPlayed.take(10).map(
                      (entry) => TrackTile(
                        track: entry.track,
                        contextQueue:
                            libState.mostPlayed.map((e) => e.track).toList(),
                        trailingExtra: Text(
                          '${entry.playCount}x',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white54),
                        ),
                      ),
                    ),
              ]),
            ),
          ),
      ],
    );
  }
}

class _CustomPlaylistDetailScreen extends ConsumerWidget {
  final String playlistId;
  const _CustomPlaylistDetailScreen({required this.playlistId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final libState = ref.watch(libraryControllerProvider);
    final pl = libState.playlists.where((p) => p.id == playlistId).firstOrNull;
    if (pl == null) {
      return const Scaffold(body: Center(child: Text('Playlist tidak ditemukan')));
    }

    return Scaffold(
      body: AmbientMeshBackground(
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                floating: true,
                title: Text(pl.name),
                actions: [
                  if (pl.tracks.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.download_rounded),
                      tooltip: 'Download Semua Lagu Offline',
                      onPressed: () {
                        ref
                            .read(downloadManagerProvider.notifier)
                            .downloadBatch(pl.tracks);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Mengunduh ${pl.tracks.length} lagu untuk offline...'),
                          ),
                        );
                      },
                    ),
                ],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (pl.tracks.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: LiquidGlassButton(
                          chromatic: true,
                          onTap: () => ref
                              .read(playerControllerProvider.notifier)
                              .playTrack(pl.tracks.first,
                                  customQueue: pl.tracks),
                          child: Center(
                            child: Text(
                              'Play All (${pl.tracks.length} lagu)',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                    ...pl.tracks.map(
                      (t) => TrackTile(
                        track: t,
                        contextQueue: pl.tracks,
                        trailingExtra: IconButton(
                          icon: const Icon(Icons.remove_circle_outline,
                              size: 19, color: Colors.white54),
                          onPressed: () => ref
                              .read(libraryControllerProvider.notifier)
                              .removeTrackFromPlaylist(pl.id, t.videoId ?? t.id),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _TabPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: LiquidGlassSurface(
        borderRadius: BorderRadius.circular(999),
        style: active ? LiquidGlassStyle.prominent : LiquidGlassStyle.subtle,
        tintColor: active ? accent.withOpacity(0.28) : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
