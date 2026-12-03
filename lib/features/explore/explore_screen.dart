import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/track_artwork.dart';
import '../../core/widgets/track_tile.dart';
import '../../data/api/ytmusic_client.dart';
import '../../data/models/music_models.dart';
import '../browse/browse_detail_screen.dart';
import '../player/player_controller.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  int _tab = 0; // 0 = Top Charts, 1 = Moods & Genres
  bool _loadingCharts = true;
  bool _loadingMoods = false;
  String _chartTitle = 'Top Charts';
  List<MusicTrack> _chartSongs = [];
  List<MusicTrack> _chartArtists = [];
  Map<String, List<MoodCategory>> _moods = {};
  MoodCategory? _selectedMood;
  List<MusicTrack> _moodPlaylists = [];

  @override
  void initState() {
    super.initState();
    _loadCharts();
  }

  Future<void> _loadCharts() async {
    final country = ref.read(glassSettingsProvider).regionCode;
    setState(() => _loadingCharts = true);
    try {
      final res =
          await ref.read(ytMusicClientProvider).getCharts(country: country);
      if (mounted) {
        setState(() {
          _chartTitle = res.title;
          _chartSongs = res.songs;
          _chartArtists = res.artists;
          _loadingCharts = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingCharts = false);
    }
  }

  Future<void> _loadMoods() async {
    if (_moods.isNotEmpty) return;
    setState(() => _loadingMoods = true);
    try {
      final res = await ref.read(ytMusicClientProvider).getMoodCategories();
      if (mounted) {
        setState(() {
          _moods = res;
          _loadingMoods = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMoods = false);
    }
  }

  Future<void> _openMood(MoodCategory cat) async {
    setState(() {
      _selectedMood = cat;
      _loadingMoods = true;
    });
    try {
      final pls =
          await ref.read(ytMusicClientProvider).getMoodPlaylists(cat.params);
      if (mounted) {
        setState(() {
          _moodPlaylists = pls;
          _loadingMoods = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMoods = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(glassSettingsProvider);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Explore',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                LiquidGlassSurface(
                  borderRadius: BorderRadius.circular(999),
                  style: LiquidGlassStyle.standard,
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tab = 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: _tab == 0
                                  ? Colors.white.withOpacity(0.18)
                                  : Colors.transparent,
                            ),
                            child: const Center(
                              child: Text(
                                'Top Charts',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _tab = 1);
                            _loadMoods();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: _tab == 1
                                  ? Colors.white.withOpacity(0.18)
                                  : Colors.transparent,
                            ),
                            child: const Center(
                              child: Text(
                                'Moods & Genres',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        if (_tab == 0) ...[
          // Country selector pills
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: ['ID', 'US', 'JP', 'GB', 'KR'].map((code) {
                  final active = settings.regionCode == code;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(code),
                      selected: active,
                      onSelected: (_) async {
                        await ref
                            .read(glassSettingsProvider.notifier)
                            .update(settings.copyWith(regionCode: code));
                        _loadCharts();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          if (_loadingCharts)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 175),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _chartTitle,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_chartSongs.isNotEmpty)
                        LiquidGlassButton(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 7),
                          onTap: () => ref
                              .read(playerControllerProvider.notifier)
                              .playTrack(_chartSongs.first,
                                  customQueue: _chartSongs),
                          child: const Text(
                            'Play Top',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ..._chartSongs.take(25).map(
                        (t) => TrackTile(track: t, contextQueue: _chartSongs),
                      ),
                  if (_chartArtists.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Top Artists',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 160,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _chartArtists.take(12).length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (_, i) {
                          final a = _chartArtists[i];
                          return GestureDetector(
                            onTap: () {
                              if (a.browseId != null) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => BrowseDetailScreen(
                                      browseId: a.browseId!,
                                      initialTitle: a.title,
                                    ),
                                  ),
                                );
                              }
                            },
                            child: SizedBox(
                              width: 112,
                              child: Column(
                                children: [
                                  TrackArtwork(
                                    imageUrl: a.thumbnailUrl,
                                    size: 104,
                                    borderRadius: 999,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    a.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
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
        ] else ...[
          if (_loadingMoods)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_selectedMood != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 175),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Row(
                    children: [
                      LiquidGlassButton(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        onTap: () => setState(() => _selectedMood = null),
                        child: const Text('← Semua Mood'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _selectedMood!.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.82,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: _moodPlaylists.length,
                    itemBuilder: (_, idx) {
                      final pl = _moodPlaylists[idx];
                      return GestureDetector(
                        onTap: () {
                          if (pl.browseId != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => BrowseDetailScreen(
                                  browseId: pl.browseId!,
                                  initialTitle: pl.title,
                                ),
                              ),
                            );
                          }
                        },
                        child: LiquidGlassSurface(
                          borderRadius: BorderRadius.circular(20),
                          style: LiquidGlassStyle.subtle,
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Center(
                                  child: TrackArtwork(
                                    imageUrl: pl.thumbnailUrl,
                                    size: 140,
                                    borderRadius: 14,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                pl.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                pl.artist,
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
                ]),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 175),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  for (final entry in _moods.entries) ...[
                    const SizedBox(height: 12),
                    Text(
                      entry.key,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: entry.value.map((cat) {
                        return LiquidGlassButton(
                          borderRadius: BorderRadius.circular(16),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          onTap: () => _openMood(cat),
                          child: Text(
                            cat.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ]),
              ),
            ),
        ],
      ],
    );
  }
}
