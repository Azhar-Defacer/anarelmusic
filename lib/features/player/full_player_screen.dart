import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/liquid_glass/ambient_mesh_background.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/widgets/track_artwork.dart';
import '../../data/models/music_models.dart';
import '../depth_studio/depth_studio_screen.dart';
import '../depth_studio/iphone_music_card.dart';
import '../downloads/download_manager.dart';
import '../library/library_controller.dart';
import 'player_controller.dart';
import 'player_sheets.dart';

class FullPlayerScreen extends ConsumerStatefulWidget {
  const FullPlayerScreen({super.key});

  @override
  ConsumerState<FullPlayerScreen> createState() => _FullPlayerScreenState();
}

class _FullPlayerScreenState extends ConsumerState<FullPlayerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _vizCtrl;
  bool _useLiveDepth = true;

  @override
  void initState() {
    super.initState();
    _vizCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _vizCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerControllerProvider);
    final dlState = ref.watch(downloadManagerProvider);
    final libState = ref.watch(libraryControllerProvider);
    final liveDepth = ref.watch(liveDepthThemeProvider);
    final track = state.currentTrack;

    if (track == null) {
      return const Scaffold(
        body: Center(child: Text('Tidak ada lagu yang diputar')),
      );
    }

    final accent = Theme.of(context).colorScheme.primary;
    final isLiked = libState.isLiked(track.videoId ?? track.id);
    final isDownloaded =
        track.isOfflineAvailable || dlState.isDownloaded(track.videoId ?? track.id);
    final dlTask = dlState.taskFor(track.videoId ?? track.id);
    final durSec = math.max(state.duration.inSeconds, 1);
    final posSec = state.position.inSeconds.clamp(0, durSec);
    final progress = (posSec / durSec).clamp(0.0, 1.0);

    // LIVE DEPTH NOW PLAYING MODE (from Depth Music Studio!)
    if (liveDepth != null &&
        _useLiveDepth &&
        File(liveDepth.originalImagePath).existsSync()) {
      return Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(File(liveDepth.originalImagePath), fit: BoxFit.cover),
            Center(
              child: Transform.translate(
                offset: liveDepth.cardOffset,
                child: Transform.scale(
                  scale: liveDepth.cardScale,
                  child: IPhoneMusicCard(
                    track: track,
                    progress: progress,
                    isPlaying: state.isPlaying,
                    isLiked: isLiked,
                    cardTheme: liveDepth.cardTheme,
                    tiltY: liveDepth.tiltY,
                    tiltZ: liveDepth.tiltZ,
                    showSparkles: liveDepth.showSparkles,
                    onPlayPause: () => ref
                        .read(playerControllerProvider.notifier)
                        .togglePlayPause(),
                    onNext: () =>
                        ref.read(playerControllerProvider.notifier).nextTrack(),
                    onPrev: () => ref
                        .read(playerControllerProvider.notifier)
                        .previousTrack(),
                  ),
                ),
              ),
            ),
            if (liveDepth.subjectCutoutBytes != null)
              IgnorePointer(
                child: Image.memory(
                  liveDepth.subjectCutoutBytes!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        LiquidGlassButton(
                          padding: const EdgeInsets.all(10),
                          onTap: () => Navigator.pop(context),
                          child: const Icon(Icons.keyboard_arrow_down_rounded,
                              color: Colors.white),
                        ),
                        LiquidGlassButton(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          onTap: () => setState(() => _useLiveDepth = false),
                          child: const Text(
                            'Standard View',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    LiquidGlassSurface(
                      borderRadius: BorderRadius.circular(28),
                      style: LiquidGlassStyle.prominent,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.skip_previous_rounded,
                                color: Colors.white, size: 30),
                            onPressed: () => ref
                                .read(playerControllerProvider.notifier)
                                .previousTrack(),
                          ),
                          IconButton(
                            icon: Icon(
                              state.isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                              color: Colors.white,
                              size: 46,
                            ),
                            onPressed: () => ref
                                .read(playerControllerProvider.notifier)
                                .togglePlayPause(),
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_next_rounded,
                                color: Colors.white, size: 30),
                            onPressed: () => ref
                                .read(playerControllerProvider.notifier)
                                .nextTrack(),
                          ),
                          IconButton(
                            icon: const Icon(Icons.lyrics_rounded,
                                color: Colors.white),
                            onPressed: () => showSyncedLyricsSheet(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // STANDARD LIQUID GLASS FULL PLAYER
    return Scaffold(
      body: AmbientMeshBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Column(
              children: [
                // Top Bar
                Row(
                  children: [
                    LiquidGlassButton(
                      padding: const EdgeInsets.all(10),
                      onTap: () => Navigator.pop(context),
                      child: const Icon(Icons.keyboard_arrow_down_rounded,
                          size: 22),
                    ),
                    const Spacer(),
                    Column(
                      children: [
                        Text(
                          isDownloaded ? 'PLAYING OFFLINE' : 'NOW PLAYING',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                            color: isDownloaded
                                ? Colors.greenAccent.shade400
                                : Colors.white60,
                          ),
                        ),
                        if (state.sleepTimerRemaining != null)
                          Text(
                            'Sleep: ${formatDuration(state.sleepTimerRemaining!)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    if (liveDepth != null)
                      LiquidGlassButton(
                        padding: const EdgeInsets.all(10),
                        onTap: () => setState(() => _useLiveDepth = true),
                        child: const Icon(Icons.layers_rounded, size: 20),
                      )
                    else
                      LiquidGlassButton(
                        padding: const EdgeInsets.all(10),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const DrivingModeScreen(),
                            ),
                          );
                        },
                        child: const Icon(Icons.directions_car_rounded, size: 20),
                      ),
                  ],
                ),

                const Spacer(),

                // Interactive Artwork + Liquid Audio Visualizer + Swipe/Double-Tap Gestures
                GestureDetector(
                  onHorizontalDragEnd: (details) {
                    final v = details.primaryVelocity ?? 0;
                    if (v < -250) {
                      HapticFeedback.lightImpact();
                      ref.read(playerControllerProvider.notifier).nextTrack();
                    } else if (v > 250) {
                      HapticFeedback.lightImpact();
                      ref
                          .read(playerControllerProvider.notifier)
                          .previousTrack();
                    }
                  },
                  onDoubleTapDown: (details) {
                    final w = MediaQuery.of(context).size.width;
                    final delta = details.globalPosition.dx < w / 2 ? -10 : 10;
                    HapticFeedback.selectionClick();
                    ref
                        .read(playerControllerProvider.notifier)
                        .seekRelative(delta);
                  },
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Liquid Audio Visualizer Halo
                      AnimatedBuilder(
                        animation: _vizCtrl,
                        builder: (context, _) {
                          return CustomPaint(
                            size: const Size(292, 292),
                            painter: _LiquidVisualizerPainter(
                              phase: _vizCtrl.value * 2 * math.pi,
                              active: state.isPlaying,
                              color: accent,
                            ),
                          );
                        },
                      ),
                      LiquidGlassSurface(
                        borderRadius: BorderRadius.circular(30),
                        style: LiquidGlassStyle.prominent,
                        enableChromaticBorder: state.isPlaying,
                        padding: const EdgeInsets.all(8),
                        child: TrackArtwork(
                          imageUrl: track.thumbnailUrl,
                          localPath: track.localArtworkPath,
                          size: 252,
                          borderRadius: 24,
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Title, Artist, Like & Download
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (track.videoId != null)
                      IconButton(
                        icon: dlTask != null &&
                                dlTask.status == DownloadStatus.downloading
                            ? SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  value: dlTask.progress,
                                  strokeWidth: 2.4,
                                  color: accent,
                                ),
                              )
                            : Icon(
                                isDownloaded
                                    ? Icons.offline_pin_rounded
                                    : Icons.download_for_offline_outlined,
                                color: isDownloaded
                                    ? Colors.greenAccent.shade400
                                    : Colors.white70,
                                size: 26,
                              ),
                        onPressed: isDownloaded
                            ? null
                            : () => ref
                                .read(downloadManagerProvider.notifier)
                                .downloadTrack(track),
                      ),
                    IconButton(
                      icon: Icon(
                        isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isLiked ? const Color(0xFFFF2828) : Colors.white70,
                        size: 26,
                      ),
                      onPressed: () => ref
                          .read(libraryControllerProvider.notifier)
                          .toggleLike(track),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Scrubber + A-B Loop indicator
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 7),
                    activeTrackColor: accent,
                    inactiveTrackColor: Colors.white.withOpacity(0.18),
                    thumbColor: Colors.white,
                  ),
                  child: Slider(
                    value: posSec.toDouble(),
                    min: 0,
                    max: durSec.toDouble(),
                    onChanged: (v) => ref
                        .read(playerControllerProvider.notifier)
                        .seek(Duration(seconds: v.round())),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        formatDuration(state.position),
                        style: const TextStyle(fontSize: 11.5, color: Colors.white60),
                      ),
                      if (state.loopPointA != null)
                        Text(
                          'A-B: ${formatDuration(state.loopPointA!)} → ${state.loopPointB != null ? formatDuration(state.loopPointB!) : "..."}',
                          style: TextStyle(
                            fontSize: 11,
                            color: accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      Text(
                        formatDuration(state.duration),
                        style: const TextStyle(fontSize: 11.5, color: Colors.white60),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Transport Controls in Liquid Glass Capsule
                LiquidGlassSurface(
                  borderRadius: BorderRadius.circular(999),
                  style: LiquidGlassStyle.prominent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.shuffle_rounded,
                          color: state.isShuffle ? accent : Colors.white60,
                        ),
                        onPressed: () => ref
                            .read(playerControllerProvider.notifier)
                            .toggleShuffle(),
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_previous_rounded, size: 34),
                        onPressed: () => ref
                            .read(playerControllerProvider.notifier)
                            .previousTrack(),
                      ),
                      LiquidGlassButton(
                        chromatic: true,
                        padding: const EdgeInsets.all(14),
                        tintColor: accent.withOpacity(0.32),
                        onTap: () => ref
                            .read(playerControllerProvider.notifier)
                            .togglePlayPause(),
                        child: Icon(
                          state.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 34,
                          color: Colors.white,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next_rounded, size: 34),
                        onPressed: () => ref
                            .read(playerControllerProvider.notifier)
                            .nextTrack(),
                      ),
                      IconButton(
                        icon: Icon(
                          state.repeatMode == PlayerRepeatMode.one
                              ? Icons.repeat_one_rounded
                              : Icons.repeat_rounded,
                          color: state.repeatMode != PlayerRepeatMode.off
                              ? accent
                              : Colors.white60,
                        ),
                        onPressed: () => ref
                            .read(playerControllerProvider.notifier)
                            .cycleRepeatMode(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Bottom Utility Bar (Lyrics, Queue, EQ/Speed/AB, Sleep, Depth Studio)
                LiquidGlassSurface(
                  borderRadius: BorderRadius.circular(22),
                  style: LiquidGlassStyle.subtle,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ToolIcon(
                        icon: Icons.lyrics_rounded,
                        label: 'Lyrics',
                        onTap: () => showSyncedLyricsSheet(context),
                      ),
                      _ToolIcon(
                        icon: Icons.queue_music_rounded,
                        label: 'Queue',
                        onTap: () => showQueueSheet(context),
                      ),
                      _ToolIcon(
                        icon: Icons.tune_rounded,
                        label: 'EQ & FX',
                        onTap: () => showEqualizerAndAudioSheet(context),
                      ),
                      _ToolIcon(
                        icon: Icons.bedtime_rounded,
                        label: 'Sleep',
                        onTap: () => showSleepTimerSheet(context),
                      ),
                      _ToolIcon(
                        icon: Icons.auto_awesome_rounded,
                        label: 'Depth',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const DepthStudioScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ToolIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: Colors.white.withOpacity(0.88)),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(fontSize: 10.5, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiquidVisualizerPainter extends CustomPainter {
  final double phase;
  final bool active;
  final Color color;

  _LiquidVisualizerPainter({
    required this.phase,
    required this.active,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = size.width * 0.45;
    final path = Path();
    const steps = 64;
    for (int i = 0; i <= steps; i++) {
      final theta = (i / steps) * 2 * math.pi;
      final amp = active
          ? (6.0 * math.sin(theta * 5 + phase) +
              4.0 * math.cos(theta * 3 - phase * 1.4))
          : 1.5;
      final r = baseR + amp;
      final x = center.dx + r * math.cos(theta);
      final y = center.dy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = color.withOpacity(active ? 0.55 : 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _LiquidVisualizerPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.active != active ||
      oldDelegate.color != color;
}
