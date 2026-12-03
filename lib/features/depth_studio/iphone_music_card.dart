import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/widgets/track_artwork.dart';
import '../../data/models/music_models.dart';

enum IPhoneCardTheme { darkGlass, frostLight, obsidianCrimson }

/// Authentic iPhone / iOS Lockscreen Music Player Card for Depth Poster Studio
/// and Live Depth Now Playing mode.
/// Matches the user's reference photo: large square album cover at top, title/artist/heart,
/// sleek progress scrubber with elapsed & remaining timestamps, prev/play-pause/next,
/// volume slider, 3D perspective tilt, and subtle corner sparkle glow.
class IPhoneMusicCard extends StatelessWidget {
  final MusicTrack track;
  final double progress; // 0.0 - 1.0
  final bool isPlaying;
  final bool isLiked;
  final IPhoneCardTheme cardTheme;
  final double tiltY; // -0.45 to +0.45 rad (3D perspective)
  final double tiltZ; // -0.35 to +0.35 rad (2D tilt)
  final bool showSparkles;
  final VoidCallback? onPlayPause;
  final VoidCallback? onNext;
  final VoidCallback? onPrev;

  const IPhoneMusicCard({
    super.key,
    required this.track,
    this.progress = 0.35,
    this.isPlaying = true,
    this.isLiked = true,
    this.cardTheme = IPhoneCardTheme.darkGlass,
    this.tiltY = 0.14,
    this.tiltZ = -0.06,
    this.showSparkles = true,
    this.onPlayPause,
    this.onNext,
    this.onPrev,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = cardTheme == IPhoneCardTheme.frostLight;
    final fg = isLight ? Colors.black87 : Colors.white;
    final fgSub = isLight ? Colors.black54 : Colors.white70;

    final totalSec = track.durationSeconds > 0 ? track.durationSeconds : 210;
    final elapsedSec = (totalSec * progress).round();
    final remSec = math.max(0, totalSec - elapsedSec);

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0016)
      ..rotateY(tiltY)
      ..rotateZ(tiltZ);

    final bgColors = switch (cardTheme) {
      IPhoneCardTheme.darkGlass => [
          const Color(0xFF2A2A32).withOpacity(0.76),
          const Color(0xFF141418).withOpacity(0.84),
        ],
      IPhoneCardTheme.frostLight => [
          Colors.white.withOpacity(0.84),
          const Color(0xFFE6E9F0).withOpacity(0.76),
        ],
      IPhoneCardTheme.obsidianCrimson => [
          const Color(0xFF2B1216).withOpacity(0.82),
          const Color(0xFF0E0E12).withOpacity(0.88),
        ],
    };

    return Transform(
      alignment: Alignment.center,
      transform: matrix,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 196,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.45),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: bgColors,
                    ),
                    border: Border.all(
                      color: Colors.white.withOpacity(isLight ? 0.85 : 0.28),
                      width: 1.1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Large iPhone-style rounded square cover art
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: AspectRatio(
                          aspectRatio: 1.0,
                          child: TrackArtwork(
                            imageUrl: track.thumbnailUrl,
                            localPath: track.localArtworkPath,
                            size: 174,
                            borderRadius: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 9),

                      // Mini branding + Heart
                      Row(
                        children: [
                          Icon(Icons.graphic_eq_rounded, size: 11, color: fgSub),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'AnarelMusic',
                              style: TextStyle(
                                fontSize: 9,
                                color: fgSub,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Icon(
                            isLiked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 14,
                            color: isLiked
                                ? const Color(0xFFFF3B30)
                                : fgSub,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),

                      // Song title & artist
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: fg,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: fgSub,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // iOS Progress bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Stack(
                          children: [
                            Container(
                              height: 3.5,
                              color: fg.withOpacity(0.18),
                            ),
                            FractionallySizedBox(
                              widthFactor: progress.clamp(0.0, 1.0),
                              child: Container(
                                height: 3.5,
                                color: fg.withOpacity(0.92),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            formatDuration(Duration(seconds: elapsedSec)),
                            style: TextStyle(fontSize: 8.5, color: fgSub),
                          ),
                          Text(
                            '-${formatDuration(Duration(seconds: remSec))}',
                            style: TextStyle(fontSize: 8.5, color: fgSub),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // iOS Transport Controls
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          GestureDetector(
                            onTap: onPrev,
                            child: Icon(
                              Icons.fast_rewind_rounded,
                              size: 20,
                              color: fg,
                            ),
                          ),
                          GestureDetector(
                            onTap: onPlayPause,
                            child: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 26,
                              color: fg,
                            ),
                          ),
                          GestureDetector(
                            onTap: onNext,
                            child: Icon(
                              Icons.fast_forward_rounded,
                              size: 20,
                              color: fg,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // iOS Bottom Volume bar
                      Row(
                        children: [
                          Icon(Icons.volume_down_rounded, size: 11, color: fgSub),
                          const SizedBox(width: 5),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: Container(
                                height: 3,
                                color: fg.withOpacity(0.18),
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: 0.72,
                                  child: Container(color: fg.withOpacity(0.8)),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Icon(Icons.volume_up_rounded, size: 11, color: fgSub),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Corner sparkle accent (inspired by user's reference photo)
          if (showSparkles)
            Positioned(
              top: -8,
              left: -8,
              child: Icon(
                Icons.auto_awesome,
                size: 20,
                color: Colors.white.withOpacity(0.92),
                shadows: const [
                  Shadow(color: Colors.white, blurRadius: 12),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
