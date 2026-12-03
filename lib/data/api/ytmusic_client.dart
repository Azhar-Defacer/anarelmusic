import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/music_models.dart';

/// Full Dart port of AnarelMusic `api/index.ts` (YouTube Music InnerTube WEB_REMIX engine).
/// Runs natively on Android without needing a separate backend server, with parallel
/// requests and in-memory caching.
class YTMusicClient {
  static const String _baseUrl = 'https://music.youtube.com/youtubei/v1';

  static const Map<String, String?> _searchParamMap = {
    'all': null,
    'songs': 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D',
    'videos': 'EgWKAQIQAWoKEAkQBRAKEAMQBA%3D%3D',
    'albums': 'EgWKAQIYAWoKEAkQBRAKEAMQBA%3D%3D',
    'artists': 'EgWKAQIgAWoKEAkQBRAKEAMQBA%3D%3D',
    'playlists': 'EgWKAQIoAWoKEAkQBRAKEAMQBA%3D%3D',
  };

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      headers: {
        'Content-Type': 'application/json',
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
        'Origin': 'https://music.youtube.com',
        'Referer': 'https://music.youtube.com/',
      },
    ),
  );

  final Map<String, ({DateTime ts, dynamic data})> _cache = {};

  T? _getCached<T>(String key, {Duration ttl = const Duration(minutes: 5)}) {
    final hit = _cache[key];
    if (hit == null) return null;
    if (DateTime.now().difference(hit.ts) > ttl) {
      _cache.remove(key);
      return null;
    }
    return hit.data as T;
  }

  void _setCache(String key, dynamic data) {
    _cache[key] = (ts: DateTime.now(), data: data);
  }

  Future<Map<String, dynamic>> _request(
    String endpoint,
    Map<String, dynamic> body, {
    String hl = 'en',
    String gl = 'ID',
  }) async {
    final payload = {
      'context': {
        'client': {
          'clientName': 'WEB_REMIX',
          'clientVersion': '1.20240601.01.00',
          'hl': hl,
          'gl': gl,
        },
        'user': <String, dynamic>{},
      },
      ...body,
    };

    final res = await _dio.post(
      '$_baseUrl/$endpoint?prettyPrint=false',
      data: payload,
    );
    if (res.data is Map<String, dynamic>) {
      return res.data as Map<String, dynamic>;
    }
    return {};
  }

  String _upgradeThumb(String? url) {
    if (url == null || url.isEmpty) return '';
    return url
        .replaceAll(RegExp(r'=w\d+-h\d+'), '=w544-h544')
        .replaceAll(RegExp(r'=s\d+'), '=s544');
  }

  String _extractBestThumb(dynamic renderer) {
    final thumbs = renderer?['thumbnail']?['musicThumbnailRenderer']
            ?['thumbnail']?['thumbnails'] ??
        renderer?['thumbnail']?['croppedSquareThumbnailRenderer']?['thumbnail']
            ?['thumbnails'] ??
        renderer?['thumbnailRenderer']?['musicThumbnailRenderer']?['thumbnail']
            ?['thumbnails'] ??
        renderer?['thumbnail']?['thumbnails'];
    if (thumbs is List && thumbs.isNotEmpty) {
      final last = thumbs.last;
      if (last is Map && last['url'] is String) {
        return _upgradeThumb(last['url'] as String);
      }
    }
    return '';
  }

  int _parseDurationSeconds(String? duration) {
    if (duration == null) return 0;
    final trimmed = duration.trim();
    if (!RegExp(r'^\d+(:\d+)+$').hasMatch(trimmed)) return 0;
    final parts = trimmed.split(':').map((e) => int.tryParse(e) ?? 0).toList();
    if (parts.length == 2) return parts[0] * 60 + parts[1];
    if (parts.length == 3) return parts[0] * 3600 + parts[1] * 60 + parts[2];
    return 0;
  }

  MusicTrack? _parseResponsiveListItem(
    dynamic item, {
    String defaultType = 'song',
  }) {
    final r = item?['musicResponsiveListItemRenderer'] ?? item;
    if (r is! Map || r['flexColumns'] is! List) return null;

    final flexCols = r['flexColumns'] as List;
    final col0Runs = flexCols.isNotEmpty
        ? (flexCols[0]?['musicResponsiveListItemFlexColumnRenderer']?['text']
                ?['runs'] as List? ??
            [])
        : [];
    final titleRun = col0Runs.isNotEmpty ? col0Runs.first : null;
    final title = (titleRun?['text'] ?? '').toString().trim();
    if (title.isEmpty) return null;

    final videoId = (r['playlistItemData']?['videoId'] ??
            titleRun?['navigationEndpoint']?['watchEndpoint']?['videoId'] ??
            r['overlay']?['musicItemThumbnailOverlayRenderer']?['content']
                ?['musicPlayButtonRenderer']?['playNavigationEndpoint']
                ?['watchEndpoint']?['videoId'])
        ?.toString();

    final browseId = (r['navigationEndpoint']?['browseEndpoint']?['browseId'] ??
            titleRun?['navigationEndpoint']?['browseEndpoint']?['browseId'])
        ?.toString();

    final playlistId = (titleRun?['navigationEndpoint']?['watchEndpoint']
                ?['playlistId'] ??
            r['overlay']?['musicItemThumbnailOverlayRenderer']?['content']
                ?['musicPlayButtonRenderer']?['playNavigationEndpoint']
                ?['watchEndpoint']?['playlistId'])
        ?.toString();

    String resultType = defaultType;
    if (browseId != null) {
      if (browseId.startsWith('MPRE') || browseId.startsWith('OLAK')) {
        resultType = 'album';
      } else if (browseId.startsWith('UC') || browseId.startsWith('MPLA')) {
        resultType = 'artist';
      } else if (browseId.startsWith('VL') ||
          browseId.startsWith('PL') ||
          browseId.startsWith('RD')) {
        resultType = 'playlist';
      }
    } else if (videoId != null &&
        (defaultType == 'album' ||
            defaultType == 'artist' ||
            defaultType == 'playlist')) {
      resultType = 'song';
    }

    final allMetaRuns = <dynamic>[];
    for (int i = 1; i < flexCols.length; i++) {
      final runs = flexCols[i]?['musicResponsiveListItemFlexColumnRenderer']
          ?['text']?['runs'];
      if (runs is List) allMetaRuns.addAll(runs);
    }
    if (r['fixedColumns'] is List) {
      for (final fc in r['fixedColumns'] as List) {
        final runs = fc?['musicResponsiveListItemFixedColumnRenderer']?['text']
            ?['runs'];
        if (runs is List) allMetaRuns.addAll(runs);
      }
    }

    final artists = <String>[];
    String? artistId;
    String? album;
    String? albumId;
    String? duration;
    final subtitleParts = <String>[];

    for (final run in allMetaRuns) {
      final text = (run?['text'] ?? '').toString().trim();
      if (text.isEmpty ||
          text == '•' ||
          text == '·' ||
          text == '&' ||
          text == ',') {
        continue;
      }
      subtitleParts.add(text);
      final runBrowseId =
          run?['navigationEndpoint']?['browseEndpoint']?['browseId']?.toString();
      if (runBrowseId != null) {
        if (runBrowseId.startsWith('UC') || runBrowseId.startsWith('MPLA')) {
          artists.add(text);
          artistId ??= runBrowseId;
        } else if (runBrowseId.startsWith('MPRE') ||
            runBrowseId.startsWith('OLAK')) {
          album = text;
          albumId = runBrowseId;
        }
      } else if (RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(text)) {
        duration = text;
      } else if (artists.isEmpty &&
          !const [
            'Song',
            'Video',
            'Album',
            'Artist',
            'Playlist',
            'Single',
            'EP'
          ].contains(text) &&
          !RegExp(r'^\d{4}$').hasMatch(text) &&
          !RegExp(r'views|plays|subscribers|songs|tracks', caseSensitive: false)
              .hasMatch(text)) {
        artists.add(text);
      }
    }

    final badges = r['badges'] as List? ?? [];
    final isExplicit = badges.any((b) =>
        (b?['musicInlineBadgeRenderer']?['icon']?['iconType'] ?? '')
            .toString()
            .contains('EXPLICIT'));

    return MusicTrack(
      id: videoId ?? browseId ?? '${title}_${artists.join()}',
      videoId: videoId,
      browseId: browseId,
      playlistId: playlistId,
      resultType: resultType,
      title: title,
      artist: artists.isNotEmpty
          ? artists.join(', ')
          : (subtitleParts.isNotEmpty ? subtitleParts.first : 'YouTube Music'),
      artistId: artistId,
      album: album,
      albumId: albumId,
      durationText: duration,
      durationSeconds: _parseDurationSeconds(duration),
      thumbnailUrl: _extractBestThumb(r),
      subtitle: subtitleParts.join(' · '),
      isExplicit: isExplicit,
    );
  }

  MusicTrack? _parseTwoRowItem(dynamic item) {
    final r = item?['musicTwoRowItemRenderer'] ?? item;
    if (r is! Map) return null;

    final titleRuns = r['title']?['runs'] as List? ?? [];
    final titleRun = titleRuns.isNotEmpty ? titleRuns.first : null;
    final title = (titleRun?['text'] ?? '').toString().trim();
    if (title.isEmpty) return null;

    final nav = r['navigationEndpoint'] ?? titleRun?['navigationEndpoint'];
    final playNav = r['thumbnailOverlay']?['musicItemThumbnailOverlayRenderer']
        ?['content']?['musicPlayButtonRenderer']?['playNavigationEndpoint'];

    final videoId = (nav?['watchEndpoint']?['videoId'] ??
            playNav?['watchEndpoint']?['videoId'])
        ?.toString();
    final browseId = nav?['browseEndpoint']?['browseId']?.toString();
    final playlistId = (nav?['watchEndpoint']?['playlistId'] ??
            playNav?['watchEndpoint']?['playlistId'])
        ?.toString();

    String resultType = 'playlist';
    if (videoId != null) {
      resultType = 'song';
    } else if (browseId != null) {
      if (browseId.startsWith('MPRE') || browseId.startsWith('OLAK')) {
        resultType = 'album';
      } else if (browseId.startsWith('UC') || browseId.startsWith('MPLA')) {
        resultType = 'artist';
      }
    }

    final subRuns = r['subtitle']?['runs'] as List? ?? [];
    final artists = <String>[];
    String? artistId;
    final subParts = <String>[];

    for (final run in subRuns) {
      final t = (run?['text'] ?? '').toString().trim();
      if (t.isEmpty || t == '•' || t == '·') continue;
      subParts.add(t);
      final bId =
          run?['navigationEndpoint']?['browseEndpoint']?['browseId']?.toString();
      if (bId != null && (bId.startsWith('UC') || bId.startsWith('MPLA'))) {
        artists.add(t);
        artistId ??= bId;
      }
    }

    if (artists.isEmpty && subParts.isNotEmpty) {
      final cand = subParts.firstWhere(
        (p) => !const [
          'Album',
          'Single',
          'EP',
          'Playlist',
          'Artist',
          'Song',
          'Video'
        ].contains(p),
        orElse: () => subParts.first,
      );
      artists.add(cand);
    }

    return MusicTrack(
      id: videoId ?? browseId ?? title,
      videoId: videoId,
      browseId: browseId,
      playlistId: playlistId,
      resultType: resultType,
      title: title,
      artist: artists.isNotEmpty ? artists.join(', ') : 'YouTube Music',
      artistId: artistId,
      thumbnailUrl: _extractBestThumb(r),
      subtitle: subParts.join(' · '),
    );
  }

  /// 1. Home Feed (runs browse + quick picks in parallel for fast startup!)
  Future<List<HomeSection>> getHome({String gl = 'ID'}) async {
    final cacheKey = 'home_$gl';
    final cached = _getCached<List<HomeSection>>(cacheKey);
    if (cached != null) return cached;

    final results = await Future.wait([
      _request('browse', {'browseId': 'FEmusic_home'}, gl: gl)
          .catchError((_) => <String, dynamic>{}),
      _request(
        'search',
        {
          'query': gl == 'ID'
              ? 'Lagu Pop Indonesia Terbaik Hits'
              : 'Global Top Hits Songs',
          'params': _searchParamMap['songs'],
        },
        gl: gl,
      ).catchError((_) => <String, dynamic>{}),
    ]);

    final raw = results[0];
    final quickSearch = results[1];
    final sections = <HomeSection>[];

    // Quick Picks first
    final quickCols = quickSearch['contents']?['tabbedSearchResultsRenderer']
            ?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']
        ?['contents'] as List?;
    if (quickCols != null) {
      for (final c in quickCols) {
        final shelf = c?['musicShelfRenderer'];
        if (shelf != null && shelf['contents'] is List) {
          final quickTracks = <MusicTrack>[];
          for (final item in shelf['contents'] as List) {
            final p = _parseResponsiveListItem(item, defaultType: 'song');
            if (p != null && p.videoId != null) quickTracks.add(p);
          }
          if (quickTracks.isNotEmpty) {
            sections.add(
              HomeSection(
                title: gl == 'ID'
                    ? 'Quick Picks · Indonesia Hits'
                    : 'Quick Picks · Top Hits',
                contents: quickTracks,
              ),
            );
            break;
          }
        }
      }
    }

    // Home carousels
    final rawSecs = raw['contents']?['singleColumnBrowseResultsRenderer']
            ?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']
        ?['contents'] as List?;
    if (rawSecs != null) {
      for (final sec in rawSecs) {
        final carousel = sec?['musicCarouselShelfRenderer'];
        if (carousel == null) continue;
        final title = (carousel['header']?['musicCarouselShelfBasicHeaderRenderer']
                    ?['title']?['runs']?[0]?['text'] ??
                'Featured Music')
            .toString();
        final items = <MusicTrack>[];
        for (final item in (carousel['contents'] as List? ?? [])) {
          if (item['musicResponsiveListItemRenderer'] != null) {
            final p = _parseResponsiveListItem(item, defaultType: 'song');
            if (p != null) items.add(p);
          } else if (item['musicTwoRowItemRenderer'] != null) {
            final p = _parseTwoRowItem(item);
            if (p != null) items.add(p);
          }
        }
        if (items.isNotEmpty) {
          sections.add(HomeSection(title: title, contents: items));
        }
      }
    }

    if (sections.isNotEmpty) _setCache(cacheKey, sections);
    return sections;
  }

  /// 2. Search
  Future<List<MusicTrack>> search(
    String query, {
    String filter = 'songs',
    String gl = 'ID',
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final params = _searchParamMap[filter];
    final body = <String, dynamic>{'query': trimmed};
    if (params != null) body['params'] = params;

    final raw = await _request('search', body, gl: gl);
    final sectionList = raw['contents']?['tabbedSearchResultsRenderer']?['tabs']
            ?[0]?['tabRenderer']?['content']?['sectionListRenderer']
        ?['contents'] as List?;
    if (sectionList == null) return [];

    final defaultType = switch (filter) {
      'videos' => 'video',
      'albums' => 'album',
      'artists' => 'artist',
      'playlists' => 'playlist',
      _ => 'song',
    };

    final results = <MusicTrack>[];
    for (final sec in sectionList) {
      if (sec['musicCardShelfRenderer'] != null) {
        final card = sec['musicCardShelfRenderer'];
        final titleRun = (card['title']?['runs'] as List?)?.firstOrNull;
        final title = titleRun?['text']?.toString();
        final videoId = (titleRun?['navigationEndpoint']?['watchEndpoint']
                    ?['videoId'] ??
                card['buttons']?[0]?['buttonRenderer']?['command']
                    ?['watchEndpoint']?['videoId'])
            ?.toString();
        final browseId = titleRun?['navigationEndpoint']?['browseEndpoint']
                ?['browseId']
            ?.toString();
        final subRuns = card['subtitle']?['runs'] as List? ?? [];
        final subText = subRuns
            .map((r) => (r['text'] ?? '').toString().trim())
            .where((t) => t.isNotEmpty && t != '•')
            .join(' · ');
        if (title != null && (videoId != null || browseId != null)) {
          results.add(
            MusicTrack(
              id: videoId ?? browseId!,
              videoId: videoId,
              browseId: browseId,
              resultType: videoId != null
                  ? 'song'
                  : (browseId?.startsWith('UC') == true ? 'artist' : 'album'),
              title: title,
              artist: subText.isNotEmpty ? subText : 'Top Result',
              thumbnailUrl: _extractBestThumb(card),
              subtitle: subText,
            ),
          );
        }
      }
      if (sec['musicShelfRenderer'] != null) {
        for (final item in (sec['musicShelfRenderer']?['contents'] as List? ?? [])) {
          final parsed = _parseResponsiveListItem(item, defaultType: defaultType);
          if (parsed != null) results.add(parsed);
        }
      }
    }
    return results;
  }

  /// 3. Live Search Suggestions
  Future<List<String>> getSuggestions(String input) async {
    if (input.trim().length < 2) return [];
    final raw = await _request('music/get_search_suggestions', {'input': input});
    final contents = raw['contents']?[0]?['searchSuggestionsSectionRenderer']
        ?['contents'] as List?;
    if (contents == null) return [];
    final out = <String>[];
    for (final c in contents) {
      final q = c?['searchSuggestionRenderer']?['navigationEndpoint']
              ?['searchEndpoint']?['query']
          ?.toString();
      if (q != null && q.isNotEmpty) out.add(q);
    }
    return out.take(7).toList();
  }

  /// 4. Top Charts by Country
  Future<({String title, List<MusicTrack> songs, List<MusicTrack> playlists, List<MusicTrack> artists})>
      getCharts({String country = 'ID'}) async {
    final cacheKey = 'charts_$country';
    final cached = _getCached<
        ({
          String title,
          List<MusicTrack> songs,
          List<MusicTrack> playlists,
          List<MusicTrack> artists
        })>(cacheKey);
    if (cached != null) return cached;

    final raw = await _request(
      'browse',
      {
        'browseId': 'FEmusic_charts',
        'formData': {
          'selectedValues': [country]
        },
      },
      gl: country,
    );

    final rawSecs = raw['contents']?['singleColumnBrowseResultsRenderer']
            ?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']
        ?['contents'] as List? ??
        [];

    final chartPlaylists = <MusicTrack>[];
    final topArtists = <MusicTrack>[];
    final topSongs = <MusicTrack>[];

    for (final sec in rawSecs) {
      final carousel = sec?['musicCarouselShelfRenderer'];
      if (carousel == null) continue;
      final secTitle = (carousel['header']
                  ?['musicCarouselShelfBasicHeaderRenderer']?['title']?['runs']
                  ?[0]?['text'] ??
              '')
          .toString();
      for (final item in (carousel['contents'] as List? ?? [])) {
        if (item['musicTwoRowItemRenderer'] != null) {
          final p = _parseTwoRowItem(item);
          if (p != null) {
            if (p.videoId != null) {
              topSongs.add(p);
            } else {
              chartPlaylists.add(p);
            }
          }
        } else if (item['musicResponsiveListItemRenderer'] != null) {
          final p = _parseResponsiveListItem(
            item,
            defaultType:
                secTitle.toLowerCase().contains('artist') ? 'artist' : 'song',
          );
          if (p != null) {
            if (p.resultType == 'artist') {
              topArtists.add(p);
            } else {
              topSongs.add(p);
            }
          }
        }
      }
    }

    final trendingSongs = <MusicTrack>[];
    final firstPl = chartPlaylists.where((p) => p.browseId != null).firstOrNull;
    if (firstPl?.browseId != null) {
      try {
        final plDetail = await browse(firstPl!.browseId!);
        trendingSongs.addAll(plDetail.tracks);
      } catch (_) {}
    }

    if (trendingSongs.isEmpty) {
      final fallback = await search('Top 50 $country Chart Hits', gl: country);
      trendingSongs.addAll(fallback.where((t) => t.videoId != null));
    }

    final result = (
      title: firstPl?.title ?? 'Top Charts $country',
      songs: trendingSongs.isNotEmpty ? trendingSongs : topSongs,
      playlists: chartPlaylists,
      artists: topArtists,
    );
    _setCache(cacheKey, result);
    return result;
  }

  /// 5. Moods & Genres
  Future<Map<String, List<MoodCategory>>> getMoodCategories() async {
    final cached = _getCached<Map<String, List<MoodCategory>>>('moods');
    if (cached != null) return cached;

    final raw = await _request('browse', {'browseId': 'FEmusic_moods_and_genres'});
    final secs = raw['contents']?['singleColumnBrowseResultsRenderer']?['tabs']
            ?[0]?['tabRenderer']?['content']?['sectionListRenderer']
        ?['contents'] as List? ??
        [];

    final categories = <String, List<MoodCategory>>{};
    for (final sec in secs) {
      final grid = sec?['gridRenderer'];
      if (grid == null) continue;
      final sectionTitle = (grid['header']?['gridHeaderRenderer']?['title']
                  ?['runs']?[0]?['text'] ??
              'Categories')
          .toString();
      final list = <MoodCategory>[];
      for (final item in (grid['items'] as List? ?? [])) {
        final btn = item['musicNavigationButtonRenderer'];
        final title = btn?['buttonText']?['runs']?[0]?['text']?.toString();
        final params = btn?['clickCommand']?['browseEndpoint']?['params']?.toString();
        final color = (btn?['solid']?['leftStripeColor'] as num?)?.toInt();
        if (title != null && params != null) {
          list.add(MoodCategory(title: title, params: params, color: color));
        }
      }
      if (list.isNotEmpty) categories[sectionTitle] = list;
    }

    if (categories.isNotEmpty) _setCache('moods', categories);
    return categories;
  }

  Future<List<MusicTrack>> getMoodPlaylists(String params) async {
    final raw = await _request('browse', {
      'browseId': 'FEmusic_moods_and_genres_category',
      'params': params,
    });
    final secs = raw['contents']?['singleColumnBrowseResultsRenderer']?['tabs']
            ?[0]?['tabRenderer']?['content']?['sectionListRenderer']
        ?['contents'] as List? ??
        [];
    final playlists = <MusicTrack>[];
    for (final sec in secs) {
      final items = sec?['musicCarouselShelfRenderer']?['contents'] ??
          sec?['gridRenderer']?['items'] ??
          [];
      for (final item in (items as List)) {
        final p = _parseTwoRowItem(item);
        if (p != null) playlists.add(p);
      }
    }
    return playlists;
  }

  /// 6. Watch Playlist (Auto-Radio Up Next + Plain Lyrics)
  Future<({List<MusicTrack> tracks, String? plainLyrics, String? lyricsSource})>
      getWatchPlaylist(String videoId) async {
    final raw = await _request('next', {
      'videoId': videoId,
      'playlistId': 'RDAMVM$videoId',
      'isAudioOnly': true,
    });

    final watchTabs = raw['contents']?['singleColumnMusicWatchNextResultsRenderer']
            ?['tabbedRenderer']?['watchNextTabbedResultsRenderer']?['tabs']
        as List? ??
        [];

    final queueContents = watchTabs.isNotEmpty
        ? (watchTabs[0]?['tabRenderer']?['content']?['musicQueueRenderer']
                ?['content']?['playlistPanelRenderer']?['contents'] as List? ??
            [])
        : [];

    final tracks = <MusicTrack>[];
    for (final item in queueContents) {
      final pv = item?['playlistPanelVideoRenderer'];
      if (pv == null || pv['videoId'] == null) continue;
      final vid = pv['videoId'].toString();
      final title = (pv['title']?['runs']?[0]?['text'] ?? 'Unknown').toString();
      final byline = (pv['longBylineText']?['runs'] ??
          pv['shortBylineText']?['runs'] ??
          []) as List;
      final artists = <String>[];
      for (final r in byline) {
        final t = (r?['text'] ?? '').toString().trim();
        if (t.isEmpty || t == '•' || t == '·') continue;
        final bId =
            r?['navigationEndpoint']?['browseEndpoint']?['browseId']?.toString();
        if (bId != null && (bId.startsWith('UC') || bId.startsWith('MPLA'))) {
          artists.add(t);
        } else if (artists.isEmpty && !RegExp(r'^\d{4}$').hasMatch(t)) {
          artists.add(t);
        }
      }
      final duration = pv['lengthText']?['runs']?[0]?['text']?.toString();
      final thumbs = pv['thumbnail']?['thumbnails'] as List? ?? [];
      final bestThumb = thumbs.isNotEmpty
          ? _upgradeThumb(thumbs.last?['url']?.toString())
          : '';
      tracks.add(
        MusicTrack(
          id: vid,
          videoId: vid,
          title: title,
          artist: artists.isNotEmpty ? artists.join(', ') : 'YouTube Music',
          durationText: duration,
          durationSeconds: _parseDurationSeconds(duration),
          thumbnailUrl: bestThumb,
        ),
      );
    }

    String? lyricsBrowseId;
    for (final tab in watchTabs) {
      if (tab?['tabRenderer']?['title'] == 'Lyrics') {
        lyricsBrowseId = tab?['tabRenderer']?['endpoint']?['browseEndpoint']
                ?['browseId']
            ?.toString();
      }
    }

    String? plainLyrics;
    String? lyricsSource;
    if (lyricsBrowseId != null) {
      try {
        final lyrRaw = await _request('browse', {'browseId': lyricsBrowseId});
        final shelf = lyrRaw['contents']?['sectionListRenderer']?['contents']
            ?[0]?['musicDescriptionShelfRenderer'];
        final descRuns = shelf?['description']?['runs'] as List? ?? [];
        final footerRuns = shelf?['footer']?['runs'] as List? ?? [];
        final text = descRuns.map((r) => r['text'] ?? '').join();
        if (text.trim().isNotEmpty) {
          plainLyrics = text;
          lyricsSource = footerRuns.map((r) => r['text'] ?? '').join();
        }
      } catch (_) {}
    }

    return (
      tracks: tracks,
      plainLyrics: plainLyrics,
      lyricsSource: lyricsSource,
    );
  }

  /// 7. Browse Album / Playlist / Artist
  Future<BrowseDetail> browse(String rawBrowseId) async {
    String browseId = rawBrowseId.trim();
    if (!browseId.startsWith('VL') &&
        !browseId.startsWith('MPRE') &&
        !browseId.startsWith('UC') &&
        !browseId.startsWith('MPLA') &&
        !browseId.startsWith('FEmusic') &&
        !browseId.startsWith('MPTR')) {
      browseId = 'VL$browseId';
    }

    final raw = await _request('browse', {'browseId': browseId});
    final twoCol = raw['contents']?['twoColumnBrowseResultsRenderer'];

    if (twoCol != null) {
      final header = twoCol['tabs']?[0]?['tabRenderer']?['content']
              ?['sectionListRenderer']?['contents']?[0]
              ?['musicResponsiveHeaderRenderer'] ??
          twoCol['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']
              ?['contents']?[0]?['musicEditablePlaylistDetailHeaderRenderer']
              ?['header']?['musicResponsiveHeaderRenderer'];

      final title = (header?['title']?['runs']?[0]?['text'] ?? 'Collection').toString();
      final subtitle = (header?['subtitle']?['runs'] as List? ?? [])
          .map((r) => r['text'] ?? '')
          .join();
      final secondSubtitle = (header?['secondSubtitle']?['runs'] as List? ?? [])
          .map((r) => r['text'] ?? '')
          .join();
      final description = (header?['description']?['musicDescriptionShelfRenderer']
                  ?['description']?['runs'] as List? ??
              [])
          .map((r) => r['text'] ?? '')
          .join();
      final thumb = _extractBestThumb(header);

      final secContents =
          twoCol['secondaryContents']?['sectionListRenderer']?['contents'] as List? ??
              [];
      final rawTracks = (secContents.isNotEmpty
              ? (secContents[0]?['musicPlaylistShelfRenderer']?['contents'] ??
                  secContents[0]?['musicShelfRenderer']?['contents'])
              : []) as List? ??
          [];

      final tracks = <MusicTrack>[];
      for (final item in rawTracks) {
        final p = _parseResponsiveListItem(item, defaultType: 'song');
        if (p != null) {
          tracks.add(
            p.thumbnailUrl.isEmpty && thumb.isNotEmpty
                ? p.copyWith(thumbnailUrl: thumb)
                : p,
          );
        }
      }

      final isAlbum = browseId.startsWith('MPRE') || browseId.startsWith('OLAK');
      return BrowseDetail(
        type: isAlbum ? 'album' : 'playlist',
        browseId: browseId,
        title: title,
        subtitle: subtitle,
        secondSubtitle: secondSubtitle,
        description: description,
        thumbnailUrl: thumb,
        tracks: tracks,
      );
    }

    // Artist page
    final header = raw['header']?['musicImmersiveHeaderRenderer'] ??
        raw['header']?['musicVisualHeaderRenderer'] ??
        raw['header']?['musicDetailHeaderRenderer'];
    final title = (header?['title']?['runs']?[0]?['text'] ?? 'Artist').toString();
    final description = (header?['description']?['runs'] as List? ?? [])
        .map((r) => r['text'] ?? '')
        .join();
    final subscribers = (header?['subscriptionButton']
                ?['subscribeButtonRenderer']?['subscriberCountText']?['runs']
            as List? ??
        [])
        .map((r) => r['text'] ?? '')
        .join();
    final thumb = _extractBestThumb(header);

    final rawSecs = (raw['contents']?['singleColumnBrowseResultsRenderer']
                ?['tabs']?[0]?['tabRenderer']?['content']
                ?['sectionListRenderer']?['contents'] ??
            raw['contents']?['sectionListRenderer']?['contents'] ??
            []) as List;

    final tracks = <MusicTrack>[];
    final sections = <HomeSection>[];
    for (final sec in rawSecs) {
      if (sec['musicShelfRenderer'] != null) {
        final secTitle =
            (sec['musicShelfRenderer']?['title']?['runs']?[0]?['text'] ??
                    'Top Songs')
                .toString();
        final items = <MusicTrack>[];
        for (final item
            in (sec['musicShelfRenderer']?['contents'] as List? ?? [])) {
          final p = _parseResponsiveListItem(item, defaultType: 'song');
          if (p != null) {
            items.add(p);
            if (p.videoId != null) tracks.add(p);
          }
        }
        if (items.isNotEmpty) {
          sections.add(HomeSection(title: secTitle, contents: items));
        }
      } else if (sec['musicCarouselShelfRenderer'] != null) {
        final carousel = sec['musicCarouselShelfRenderer'];
        final secTitle = (carousel['header']
                    ?['musicCarouselShelfBasicHeaderRenderer']?['title']
                    ?['runs']?[0]?['text'] ??
                'Featured')
            .toString();
        final items = <MusicTrack>[];
        for (final item in (carousel['contents'] as List? ?? [])) {
          final p = item['musicTwoRowItemRenderer'] != null
              ? _parseTwoRowItem(item)
              : _parseResponsiveListItem(item, defaultType: 'song');
          if (p != null) items.add(p);
        }
        if (items.isNotEmpty) {
          sections.add(HomeSection(title: secTitle, contents: items));
        }
      }
    }

    return BrowseDetail(
      type: 'artist',
      browseId: browseId,
      title: title,
      subtitle: subscribers.isNotEmpty ? '$subscribers subscribers' : 'Artist',
      description: description,
      thumbnailUrl: thumb,
      tracks: tracks,
      sections: sections,
    );
  }
}

final ytMusicClientProvider = Provider<YTMusicClient>((ref) => YTMusicClient());
