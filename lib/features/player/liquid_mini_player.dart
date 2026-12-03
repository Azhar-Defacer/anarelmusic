import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/widgets/track_artwork.dart';
import 'full_player_screen.dart';
import 'player_controller.dart';

/// Floating Liquid Glass MiniPlayer anchored just above the KernelSU LiquidFloatingNavBar.
/// Supports swipe left/right to skip tracks and tap/swipe-up to open Full Player.
class LiquidMiniPlayer extends ConsumerWidget {
  const LiquidMiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playerControllerProvider);
    final track = state.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final accent = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final durMs = state.duration.inMilliseconds;
    final progress = durMs > 0
        ? (state.position.inMilliseconds / durMs).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: GestureDetector(
        onTap: () {
          Navigator.of(context).push(
            PageRouteBuilder(
              transitionDuration: const Duration(milliseconds: 320),
              pageBuilder: (_, __, ___) => const FullPlayerScreen(),
              transitionsBuilder: (_, anim, __, child) {
                return SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
                  ),
                  child: child,
                );
              },
            ),
          );
        },
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -250) {
            HapticFeedback.lightImpact();
            ref.read(playerControllerProvider.notifier).nextTrack();
          } else if (v > 250) {
            HapticFeedback.lightImpact();
            ref.read(playerControllerProvider.notifier).previousTrack();
          }
        },
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(24),
          style: LiquidGlassStyle.prominent,
          enableChromaticBorder: state.isPlaying,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                child: Row(
                  children: [
                    TrackArtwork(
                      imageUrl: track.thumbnailUrl,
                      localPath: track.localArtworkPath,
                      size: 44,
                      borderRadius: 12,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (state.isLoading)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: accent,
                          ),
                        ),
                      )
                    else
                      IconButton(
                        icon: Icon(
                          state.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 28,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        onPressed: () => ref
                            .read(playerControllerProvider.notifier)
                            .togglePlayPause(),
                      ),
                    IconButton(
                      icon: Icon(
                        Icons.skip_next_rounded,
                        size: 24,
                        color: isDark ? Colors.white70 : Colors.black54,
                      ),
                      onPressed: () =>
                          ref.read(playerControllerProvider.notifier).nextTrack(),
                    ),
                  ],
                ),
              ),
              // Progress hairline at bottom edge of glass bar
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 2.5,
                  backgroundColor: Colors.white.withOpacity(0.08),
                  valueColor: AlwaysStoppedAnimation(accent),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
