import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/liquid_glass/ambient_mesh_background.dart';
import 'core/liquid_glass/liquid_floating_nav_bar.dart';
import 'core/theme/app_theme.dart';
import 'features/explore/explore_screen.dart';
import 'features/home/home_screen.dart';
import 'features/library/library_screen.dart';
import 'features/player/liquid_mini_player.dart';
import 'features/search/search_screen.dart';

class AnarelMusicApp extends ConsumerWidget {
  const AnarelMusicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);
    final palette = ref.watch(ambientPaletteProvider);
    final accent = settings.themePreset == AppThemePreset.obsidianCrimson
        ? AppTheme.crimson
        : (palette.isNotEmpty ? palette.first : AppTheme.crimson);

    return MaterialApp(
      title: 'AnarelMusic',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(settings, accent),
      home: const _MainLiquidShell(),
    );
  }
}

class _MainLiquidShell extends StatefulWidget {
  const _MainLiquidShell();

  @override
  State<_MainLiquidShell> createState() => _MainLiquidShellState();
}

class _MainLiquidShellState extends State<_MainLiquidShell> {
  int _selectedIndex = 0;
  String? _pendingSearchQuery;

  static const _navItems = [
    LiquidNavItem(
      label: 'Home',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    LiquidNavItem(
      label: 'Explore',
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore_rounded,
    ),
    LiquidNavItem(
      label: 'Search',
      icon: Icons.search_rounded,
      activeIcon: Icons.search_rounded,
    ),
    LiquidNavItem(
      label: 'Library',
      icon: Icons.library_music_outlined,
      activeIcon: Icons.library_music_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      extendBody: true,
      body: AmbientMeshBackground(
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: IndexedStack(
                index: _selectedIndex,
                children: [
                  HomeScreen(
                    onQuickSearch: (artist) {
                      setState(() {
                        _pendingSearchQuery = artist;
                        _selectedIndex = 2;
                      });
                    },
                    onOpenSpotifyImport: () {
                      setState(() => _selectedIndex = 2);
                    },
                  ),
                  const ExploreScreen(),
                  SearchScreen(initialQuery: _pendingSearchQuery),
                  const LibraryScreen(),
                ],
              ),
            ),

            // Floating MiniPlayer + KernelSU Liquid Glass Capsule NavBar
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomInset > 0 ? bottomInset + 10 : 18,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LiquidMiniPlayer(),
                  LiquidFloatingNavBar(
                    selectedIndex: _selectedIndex,
                    onSelected: (i) => setState(() => _selectedIndex = i),
                    items: _navItems,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
