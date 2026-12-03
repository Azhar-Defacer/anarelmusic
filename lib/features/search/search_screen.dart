import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/track_tile.dart';
import '../../data/api/spotify_importer.dart';
import '../../data/api/ytmusic_client.dart';
import '../../data/models/music_models.dart';
import '../browse/browse_detail_screen.dart';
import '../library/library_controller.dart';
import '../player/player_controller.dart';

class SearchScreen extends ConsumerStatefulWidget {
  final String? initialQuery;
  const SearchScreen({super.key, this.initialQuery});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  String _filter = 'songs';
  List<String> _suggestions = [];
  List<MusicTrack>? _results;
  bool _isSearching = false;
  String? _spotifyImportStatus;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _ctrl.text = widget.initialQuery!;
      _executeSearch(widget.initialQuery!);
    }
  }

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != null &&
        widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery!.isNotEmpty) {
      _ctrl.text = widget.initialQuery!;
      _executeSearch(widget.initialQuery!);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String val) {
    _debounce?.cancel();
    if (val.trim().length < 2 || val.contains('spotify.com')) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 260), () async {
      try {
        final sugs = await ref.read(ytMusicClientProvider).getSuggestions(val);
        if (mounted) setState(() => _suggestions = sugs);
      } catch (_) {}
    });
  }

  Future<void> _executeSearch(String query, {String? filterOverride}) async {
    final q = query.trim();
    if (q.isEmpty) return;

    // Auto-detect Spotify URL paste!
    final spImporter = ref.read(spotifyImporterProvider);
    if (spImporter.parseSpotifyUrl(q) != null) {
      setState(() {
        _suggestions = [];
        _isSearching = true;
        _spotifyImportStatus = 'Membaca link Spotify publik...';
      });
      try {
        final imported = await spImporter.importFromUrl(
          q,
          onProgress: (m, total) {
            if (mounted) {
              setState(() {
                _spotifyImportStatus =
                    'Mencocokkan lagu Spotify → YTMusic ($m/$total)...';
              });
            }
          },
        );
        await ref.read(libraryControllerProvider.notifier).createPlaylist(
              imported.name,
              description: 'Imported from Spotify (${imported.tracks.length} songs)',
              spotifyUrl: imported.sourceUrl,
              initialTracks: imported.tracks,
            );
        if (mounted) {
          setState(() {
            _results = imported.tracks;
            _isSearching = false;
            _spotifyImportStatus = null;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Berhasil impor "${imported.name}" (${imported.tracks.length} lagu) ke Library!',
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isSearching = false;
            _spotifyImportStatus = null;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Impor Spotify gagal: $e')),
          );
        }
      }
      return;
    }

    final f = filterOverride ?? _filter;
    final gl = ref.read(glassSettingsProvider).regionCode;
    setState(() {
      _suggestions = [];
      _isSearching = true;
    });
    try {
      final res =
          await ref.read(ytMusicClientProvider).search(q, filter: f, gl: gl);
      if (mounted) {
        setState(() {
          _results = res;
          _isSearching = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Search',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                LiquidGlassSurface(
                  borderRadius: BorderRadius.circular(20),
                  style: LiquidGlassStyle.prominent,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: TextField(
                    controller: _ctrl,
                    onChanged: _onChanged,
                    onSubmitted: _executeSearch,
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Cari lagu, artis, atau paste link Spotify...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _ctrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _ctrl.clear();
                                setState(() {
                                  _suggestions = [];
                                  _results = null;
                                });
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: const [
                      ('songs', 'Songs'),
                      ('albums', 'Albums'),
                      ('artists', 'Artists'),
                      ('playlists', 'Playlists'),
                    ].map((pair) {
                      final active = _filter == pair.$1;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(pair.$2),
                          selected: active,
                          onSelected: (_) {
                            setState(() => _filter = pair.$1);
                            if (_ctrl.text.trim().isNotEmpty) {
                              _executeSearch(_ctrl.text,
                                  filterOverride: pair.$1);
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Live Autocomplete Suggestions
        if (_suggestions.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: LiquidGlassSurface(
                borderRadius: BorderRadius.circular(20),
                style: LiquidGlassStyle.standard,
                child: Column(
                  children: _suggestions.map((s) {
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.search_rounded, size: 18),
                      title: Text(s),
                      onTap: () {
                        _ctrl.text = s;
                        _executeSearch(s);
                      },
                    );
                  }).toList(),
                ),
              ),
            ),
          ),

        if (_isSearching)
          SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  if (_spotifyImportStatus != null) ...[
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _spotifyImportStatus!,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          )
        else if (_results != null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 175),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, idx) {
                  final item = _results![idx];
                  return TrackTile(
                    track: item,
                    contextQueue: _results!.where((r) => r.isPlayable).toList(),
                    onTapOverride: () {
                      if (item.videoId != null) {
                        ref.read(playerControllerProvider.notifier).playTrack(
                              item,
                              customQueue:
                                  _results!.where((r) => r.isPlayable).toList(),
                            );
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
                  );
                },
                childCount: _results!.length,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 175),
            sliver: SliverToBoxAdapter(
              child: LiquidGlassSurface(
                borderRadius: BorderRadius.circular(22),
                style: LiquidGlassStyle.subtle,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Tips Pencarian & Spotify Import',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      '• Ketik judul lagu, artis, atau album dari YouTube Music.\n'
                      '• Paste langsung link open.spotify.com/playlist/... atau album/... untuk mengimpor & mengunduh lagu Spotify secara otomatis!',
                      style: TextStyle(fontSize: 12.5, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
