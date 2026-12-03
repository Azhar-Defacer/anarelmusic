import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/track_artwork.dart';
import '../../core/widgets/track_tile.dart';
import '../../data/api/ytmusic_client.dart';
import '../../data/models/music_models.dart';
import '../browse/browse_detail_screen.dart';
import '../depth_studio/depth_studio_screen.dart';
import '../downloads/download_manager.dart';
import '../player/player_controller.dart';
import '../settings/settings_screen.dart';

final homeFeedProvider = FutureProvider<List<HomeSection>>((ref) async {
  final settings = ref.watch(glassSettingsProvider);
  if (settings.offlineMode) return [];
  final client = ref.watch(ytMusicClientProvider);
  return client.getHome(gl: settings.regionCode);
});

class HomeScreen extends ConsumerWidget {
  final ValueChanged<String> onQuickSearch;
  final VoidCallback onOpenSpotifyImport;

  const HomeScreen({
    super.key,
    required this.onQuickSearch,
    required this.onOpenSpotifyImport,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);
    final homeAsync = ref.watch(homeFeedProvider);
    final dlState = ref.watch(downloadManagerProvider);
    final accent = Theme.of(context).colorScheme.primary;

    return RefreshIndicator(
      onRefresh: () async => ref.refresh(homeFeedProvider.future),
      child: CustomScrollView(
        slivers: [
          // Liquid Glass Top Header
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            sliver: SliverToBoxAdapter(
              child: LiquidGlassSurface(
                borderRadius: BorderRadius.circular(24),
                style: LiquidGlassStyle.standard,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [accent, accent.withOpacity(0.55)],
                        ),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'AnarelMusic',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        Text(
                          settings.offlineMode
                              ? 'Offline Mode Active'
                              : 'Liquid Glass · ${settings.regionCode}',
                          style: TextStyle(
                            fontSize: 11,
                            color: settings.offlineMode
                                ? Colors.greenAccent.shade400
                                : Colors.white60,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.auto_awesome_rounded),
                      tooltip: 'Depth Music Studio',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const DepthStudioScreen(),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.tune_rounded),
                      tooltip: 'Liquid Glass Settings',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Quick Studio Action Banners (Depth Poster Studio + Spotify Importer)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const DepthStudioScreen(),
                          ),
                        );
                      },
                      child: LiquidGlassSurface(
                        borderRadius: BorderRadius.circular(22),
                        style: LiquidGlassStyle.prominent,
                        enableChromaticBorder: true,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Icon(Icons.layers_rounded,
                                size: 22, color: Color(0xFFFF4D6D)),
                            SizedBox(height: 8),
                            Text(
                              'Depth Studio',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'iPhone Card + Auto Cutout',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: onOpenSpotifyImport,
                      child: LiquidGlassSurface(
                        borderRadius: BorderRadius.circular(22),
                        style: LiquidGlassStyle.prominent,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Icon(Icons.podcasts_rounded,
                                size: 22, color: Color(0xFF1DB954)),
                            SizedBox(height: 8),
                            Text(
                              'Spotify Import',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Paste Link · Tanpa Login',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Offline Mode Quick View
          if (settings.offlineMode)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 160),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Text(
                    'Lagu Offline (${dlState.downloadedTracks.length})',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (dlState.downloadedTracks.isEmpty)
                    LiquidGlassSurface(
                      borderRadius: BorderRadius.circular(20),
                      padding: const EdgeInsets.all(20),
                      child: const Text(
                        'Belum ada lagu yang diunduh. Matikan Offline Mode di Settings untuk mencari & mengunduh lagu.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                  else
                    ...dlState.downloadedTracks.map(
                      (t) => TrackTile(
                        track: t,
                        contextQueue: dlState.downloadedTracks,
                      ),
                    ),
                ]),
              ),
            )
          else ...[
            // Featured Artists Chips
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              sliver: SliverToBoxAdapter(
                child: SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: const [
                      'Tulus',
                      'Hindia',
                      'Bernadya',
                      'Juicy Luicy',
                      'Mahalini',
                      'Nadin Amizah',
                      'Sheila On 7',
                      'The Weeknd',
                      'Yoasobi',
                      'Coldplay',
                    ].map((artist) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: LiquidGlassButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          onTap: () => onQuickSearch(artist),
                          child: Text(
                            artist,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),

            // Home Feed Sections
            homeAsync.when(
              loading: () => const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: LiquidGlassSurface(
                    borderRadius: BorderRadius.circular(22),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        const Icon(Icons.wifi_off_rounded, size: 36),
                        const SizedBox(height: 8),
                        Text('Gagal memuat Home Feed: $err'),
                        const SizedBox(height: 12),
                        LiquidGlassButton(
                          onTap: () => ref.invalidate(homeFeedProvider),
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              data: (sections) => SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 175),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    for (final sec in sections) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              sec.title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (sec.contents.any((c) => c.videoId != null))
                            TextButton(
                              onPressed: () {
                                final playable = sec.contents
                                    .where((c) => c.videoId != null)
                                    .toList();
                                if (playable.isNotEmpty) {
                                  ref
                                      .read(playerControllerProvider.notifier)
                                      .playTrack(playable.first,
                                          customQueue: playable);
                                }
                              },
                              child: const Text('Play All'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (sec.contents
                              .where((c) => c.videoId != null)
                              .length >=
                          sec.contents.length / 2)
                        ...sec.contents
                            .where((c) => c.videoId != null)
                            .take(8)
                            .map(
                              (t) => TrackTile(
                                track: t,
                                contextQueue: sec.contents
                                    .where((c) => c.videoId != null)
                                    .toList(),
                              ),
                            )
                      else
                        SizedBox(
                          height: 196,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: sec.contents.take(12).length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 12),
                            itemBuilder: (_, idx) {
                              final item = sec.contents[idx];
                              return GestureDetector(
                                onTap: () {
                                  if (item.videoId != null) {
                                    ref
                                        .read(playerControllerProvider.notifier)
                                        .playTrack(item,
                                            customQueue: sec.contents);
                                  } else if (item.browseId != null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => BrowseDetailScreen(
                                          browseId: item.browseId!,
                                          initialTitle: item.title,
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: LiquidGlassSurface(
                                  width: 144,
                                  borderRadius: BorderRadius.circular(20),
                                  style: LiquidGlassStyle.subtle,
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TrackArtwork(
                                        imageUrl: item.thumbnailUrl,
                                        size: 122,
                                        borderRadius:
                                            item.resultType == 'artist'
                                                ? 999
                                                : 14,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        item.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.white60,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ]),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
