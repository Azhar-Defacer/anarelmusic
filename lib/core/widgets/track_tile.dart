import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/music_models.dart';
import '../../features/downloads/download_manager.dart';
import '../../features/library/library_controller.dart';
import '../../features/player/player_controller.dart';
import '../liquid_glass/liquid_glass_surface.dart';
import 'track_artwork.dart';

class TrackTile extends ConsumerWidget {
  final MusicTrack track;
  final List<MusicTrack>? contextQueue;
  final VoidCallback? onTapOverride;
  final Widget? trailingExtra;

  const TrackTile({
    super.key,
    required this.track,
    this.contextQueue,
    this.onTapOverride,
    this.trailingExtra,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerState = ref.watch(playerControllerProvider);
    final dlState = ref.watch(downloadManagerProvider);
    final libState = ref.watch(libraryControllerProvider);

    final isCurrent = playerState.currentTrack?.id == track.id;
    final isDownloaded =
        track.isOfflineAvailable || dlState.isDownloaded(track.videoId ?? track.id);
    final dlTask = dlState.taskFor(track.videoId ?? track.id);
    final isLiked = libState.isLiked(track.videoId ?? track.id);
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: onTapOverride ??
            () {
              if (track.isPlayable) {
                ref.read(playerControllerProvider.notifier).playTrack(
                      track,
                      customQueue: contextQueue,
                    );
              }
            },
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(18),
          style: isCurrent ? LiquidGlassStyle.prominent : LiquidGlassStyle.subtle,
          enableChromaticBorder: isCurrent,
          tintColor: isCurrent ? accent.withOpacity(0.18) : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  TrackArtwork(
                    imageUrl: track.thumbnailUrl,
                    localPath: track.localArtworkPath,
                    size: 48,
                    borderRadius: 12,
                  ),
                  if (isCurrent)
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        playerState.isPlaying
                            ? Icons.equalizer_rounded
                            : Icons.play_arrow_rounded,
                        color: accent,
                        size: 24,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight:
                                  isCurrent ? FontWeight.w700 : FontWeight.w600,
                              color: isCurrent
                                  ? accent
                                  : (isDark ? Colors.white : Colors.black87),
                            ),
                          ),
                        ),
                        if (isDownloaded) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.offline_pin_rounded,
                            size: 15,
                            color: Colors.greenAccent.shade400,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              if (dlTask != null &&
                  dlTask.status == DownloadStatus.downloading) ...[
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    value: dlTask.progress > 0 ? dlTask.progress : null,
                    strokeWidth: 2.5,
                    color: accent,
                  ),
                ),
              ] else if (track.videoId != null && !isDownloaded) ...[
                IconButton(
                  icon: Icon(
                    Icons.download_rounded,
                    size: 20,
                    color: isDark ? Colors.white70 : Colors.black54,
                  ),
                  tooltip: 'Download Offline',
                  onPressed: () {
                    ref
                        .read(downloadManagerProvider.notifier)
                        .downloadTrack(track);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Mengunduh "${track.title}"...'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
              IconButton(
                icon: Icon(
                  isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                  color: isLiked
                      ? const Color(0xFFFF2828)
                      : (isDark ? Colors.white60 : Colors.black45),
                ),
                onPressed: () =>
                    ref.read(libraryControllerProvider.notifier).toggleLike(track),
              ),
              if (trailingExtra != null) trailingExtra!,
            ],
          ),
        ),
      ),
    );
  }
}
