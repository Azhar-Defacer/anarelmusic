import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/liquid_glass/ambient_mesh_background.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/widgets/track_artwork.dart';
import '../../core/widgets/track_tile.dart';
import '../../data/api/ytmusic_client.dart';
import '../../data/models/music_models.dart';
import '../downloads/download_manager.dart';
import '../player/player_controller.dart';

class BrowseDetailScreen extends ConsumerStatefulWidget {
  final String browseId;
  final String? initialTitle;

  const BrowseDetailScreen({
    super.key,
    required this.browseId,
    this.initialTitle,
  });

  @override
  ConsumerState<BrowseDetailScreen> createState() => _BrowseDetailScreenState();
}

class _BrowseDetailScreenState extends ConsumerState<BrowseDetailScreen> {
  BrowseDetail? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res =
          await ref.read(ytMusicClientProvider).browse(widget.browseId);
      if (mounted) {
        setState(() {
          _detail = res;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final accent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      body: AmbientMeshBackground(
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                floating: true,
                title: Text(detail?.title ?? widget.initialTitle ?? 'Detail'),
              ),
              if (_loading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                SliverFillRemaining(
                  child: Center(child: Text('Gagal memuat: $_error')),
                )
              else if (detail != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      LiquidGlassSurface(
                        borderRadius: BorderRadius.circular(26),
                        style: LiquidGlassStyle.prominent,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            TrackArtwork(
                              imageUrl: detail.thumbnailUrl,
                              size: 112,
                              borderRadius: detail.type == 'artist' ? 999 : 20,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    detail.type.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
                                      color: accent,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    detail.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (detail.subtitle.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      detail.subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.white60,
                                      ),
                                    ),
                                  ],
                                  if (detail.tracks.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        LiquidGlassButton(
                                          chromatic: true,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          onTap: () {
                                            ref
                                                .read(playerControllerProvider
                                                    .notifier)
                                                .playTrack(
                                                  detail.tracks.first,
                                                  customQueue: detail.tracks,
                                                );
                                          },
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: const [
                                              Icon(Icons.play_arrow_rounded,
                                                  size: 18),
                                              SizedBox(width: 4),
                                              Text(
                                                'Play All',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        LiquidGlassButton(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          onTap: () {
                                            ref
                                                .read(downloadManagerProvider
                                                    .notifier)
                                                .downloadBatch(detail.tracks);
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Mengunduh ${detail.tracks.length} lagu untuk offline...',
                                                ),
                                              ),
                                            );
                                          },
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: const [
                                              Icon(Icons.download_rounded,
                                                  size: 16),
                                              SizedBox(width: 4),
                                              Text(
                                                'Offline',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (detail.tracks.isNotEmpty) ...[
                        Text(
                          'Songs (${detail.tracks.length})',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...detail.tracks.map(
                          (t) => TrackTile(
                            track: t,
                            contextQueue: detail.tracks,
                          ),
                        ),
                      ],
                      for (final sec in detail.sections) ...[
                        const SizedBox(height: 16),
                        Text(
                          sec.title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 190,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: sec.contents.length,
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
                                  width: 142,
                                  borderRadius: BorderRadius.circular(20),
                                  style: LiquidGlassStyle.subtle,
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TrackArtwork(
                                        imageUrl: item.thumbnailUrl,
                                        size: 120,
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
            ],
          ),
        ),
      ),
    );
  }
}
