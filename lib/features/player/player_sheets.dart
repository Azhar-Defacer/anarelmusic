import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/liquid_glass/ambient_mesh_background.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/widgets/track_artwork.dart';
import '../../data/models/music_models.dart';
import 'player_controller.dart';

/// 1. Synced Karaoke Lyrics Sheet + Share Liquid Glass Lyric Card!
void showSyncedLyricsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SyncedLyricsSheet(),
  );
}

class _SyncedLyricsSheet extends ConsumerStatefulWidget {
  const _SyncedLyricsSheet();

  @override
  ConsumerState<_SyncedLyricsSheet> createState() => _SyncedLyricsSheetState();
}

class _SyncedLyricsSheetState extends ConsumerState<_SyncedLyricsSheet> {
  final Set<int> _selectedLines = {};
  final _cardKey = GlobalKey();

  Future<void> _shareLyricCard(MusicTrack track, List<String> lines) async {
    await showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                key: _cardKey,
                child: Container(
                  width: 310,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF28121B), Color(0xFF0E0E14)],
                    ),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.28),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          TrackArtwork(
                            imageUrl: track.thumbnailUrl,
                            localPath: track.localArtworkPath,
                            size: 46,
                            borderRadius: 12,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        lines.join('\n'),
                        style: const TextStyle(
                          fontSize: 18,
                          height: 1.45,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'AnarelMusic · Liquid Glass',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white54,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              LiquidGlassButton(
                chromatic: true,
                onTap: () async {
                  final boundary = _cardKey.currentContext?.findRenderObject()
                      as RenderRepaintBoundary?;
                  if (boundary == null) return;
                  final img = await boundary.toImage(pixelRatio: 3.0);
                  final bytes =
                      await img.toByteData(format: ui.ImageByteFormat.png);
                  if (bytes == null) return;
                  final dir = await getTemporaryDirectory();
                  final file = File(p.join(dir.path, 'anarel_lyric_card.png'));
                  await file.writeAsBytes(bytes.buffer.asUint8List());
                  await Share.shareXFiles([XFile(file.path)]);
                },
                child: const Text(
                  'Share Lyric Card',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerControllerProvider);
    final lyrics = state.lyrics;
    final track = state.currentTrack;
    final accent = Theme.of(context).colorScheme.primary;

    return LiquidGlassSurface(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      style: LiquidGlassStyle.prominent,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white30,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Lyrics',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
                if (_selectedLines.isNotEmpty && track != null)
                  LiquidGlassButton(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    onTap: () {
                      final all = lyrics!.hasSynced
                          ? lyrics.syncedLines.map((e) => e.text).toList()
                          : lyrics.plainLyrics.split('\n');
                      final picked = (_selectedLines.toList()..sort())
                          .where((i) => i < all.length)
                          .map((i) => all[i])
                          .toList();
                      _shareLyricCard(track, picked);
                    },
                    child: Text(
                      'Share Card (${_selectedLines.length})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Tap baris untuk seek · Tekan lama untuk pilih Share Lyric Card',
                style: TextStyle(fontSize: 11.5, color: Colors.white54),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: state.isLoadingLyrics
                  ? const Center(child: CircularProgressIndicator())
                  : lyrics == null
                      ? const Center(
                          child: Text(
                            'Lirik belum tersedia untuk lagu ini.',
                            style: TextStyle(color: Colors.white60),
                          ),
                        )
                      : lyrics.hasSynced
                          ? ListView.builder(
                              itemCount: lyrics.syncedLines.length,
                              itemBuilder: (_, i) {
                                final line = lyrics.syncedLines[i];
                                final nextTs = i + 1 < lyrics.syncedLines.length
                                    ? lyrics.syncedLines[i + 1].timestamp
                                    : const Duration(hours: 1);
                                final isCurrent = state.position >= line.timestamp &&
                                    state.position < nextTs;
                                final isSelected = _selectedLines.contains(i);

                                return GestureDetector(
                                  onTap: () => ref
                                      .read(playerControllerProvider.notifier)
                                      .seek(line.timestamp),
                                  onLongPress: () {
                                    setState(() {
                                      if (isSelected) {
                                        _selectedLines.remove(i);
                                      } else if (_selectedLines.length < 4) {
                                        _selectedLines.add(i);
                                      }
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    margin: const EdgeInsets.symmetric(vertical: 4),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      color: isSelected
                                          ? accent.withOpacity(0.28)
                                          : Colors.transparent,
                                    ),
                                    child: Text(
                                      line.text,
                                      style: TextStyle(
                                        fontSize: isCurrent ? 20 : 16,
                                        fontWeight: isCurrent
                                            ? FontWeight.w800
                                            : FontWeight.w500,
                                        color: isCurrent
                                            ? Colors.white
                                            : Colors.white54,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )
                          : SingleChildScrollView(
                              child: Text(
                                lyrics.plainLyrics,
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.65,
                                  color: Colors.white,
                                ),
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2. Queue Sheet with Drag-to-Reorder
void showQueueSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _QueueSheet(),
  );
}

class _QueueSheet extends ConsumerWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playerControllerProvider);
    final accent = Theme.of(context).colorScheme.primary;

    return LiquidGlassSurface(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      style: LiquidGlassStyle.prominent,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.68,
        child: Column(
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white30,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'Up Next (${state.queue.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                const Text(
                  'Drag untuk ubah urutan',
                  style: TextStyle(fontSize: 11.5, color: Colors.white54),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ReorderableListView.builder(
                itemCount: state.queue.length,
                onReorder: (o, n) => ref
                    .read(playerControllerProvider.notifier)
                    .reorderQueue(o, n),
                itemBuilder: (_, i) {
                  final t = state.queue[i];
                  final isCurrent = state.currentTrack?.id == t.id;
                  return ListTile(
                    key: ValueKey('${t.id}_$i'),
                    leading: TrackArtwork(
                      imageUrl: t.thumbnailUrl,
                      localPath: t.localArtworkPath,
                      size: 44,
                      borderRadius: 10,
                    ),
                    title: Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight:
                            isCurrent ? FontWeight.w700 : FontWeight.w500,
                        color: isCurrent ? accent : Colors.white,
                      ),
                    ),
                    subtitle: Text(
                      t.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded,
                          size: 18, color: Colors.white54),
                      onPressed: () => ref
                          .read(playerControllerProvider.notifier)
                          .removeFromQueue(i),
                    ),
                    onTap: () => ref
                        .read(playerControllerProvider.notifier)
                        .playTrack(t, customQueue: state.queue),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3. Equalizer, Bass Boost, Speed/Pitch (Slowed+Reverb) & A-B Loop Sheet
void showEqualizerAndAudioSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _EqualizerAudioSheet(),
  );
}

class _EqualizerAudioSheet extends ConsumerWidget {
  const _EqualizerAudioSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playerControllerProvider);
    final ctrl = ref.read(playerControllerProvider.notifier);

    return LiquidGlassSurface(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      style: LiquidGlassStyle.prominent,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white30,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Audio FX & Equalizer',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),

            // Loudness / Bass Boost
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Loudness / Bass Boost'),
                Text('${(state.bassBoost * 100).round()}%'),
              ],
            ),
            Slider(
              value: state.bassBoost,
              onChanged: ctrl.setBassBoost,
            ),

            // Speed & Pitch Presets (Normal, Slowed, Nightcore)
            const SizedBox(height: 6),
            const Text('Speed & Pitch Presets',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Normal (1.0x)'),
                  selected: state.speed == 1.0 && state.pitch == 1.0,
                  onSelected: (_) => ctrl.setSpeedAndPitch(speed: 1.0, pitch: 1.0),
                ),
                ChoiceChip(
                  label: const Text('Slowed (0.85x)'),
                  selected: state.speed == 0.85 && state.pitch == 0.88,
                  onSelected: (_) => ctrl.setSpeedAndPitch(speed: 0.85, pitch: 0.88),
                ),
                ChoiceChip(
                  label: const Text('Nightcore (1.2x)'),
                  selected: state.speed == 1.2 && state.pitch == 1.15,
                  onSelected: (_) => ctrl.setSpeedAndPitch(speed: 1.2, pitch: 1.15),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Playback Speed'),
                Text('${state.speed.toStringAsFixed(2)}x'),
              ],
            ),
            Slider(
              value: state.speed,
              min: 0.5,
              max: 2.0,
              divisions: 15,
              onChanged: (v) => ctrl.setSpeedAndPitch(speed: v),
            ),

            // A-B Loop
            const Divider(color: Colors.white12),
            const Text('A-B Loop (Ulang Bagian Reff)',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: LiquidGlassButton(
                    onTap: ctrl.setLoopPointA,
                    child: Center(
                      child: Text(
                        state.loopPointA != null
                            ? 'A: ${formatDuration(state.loopPointA!)}'
                            : 'Set Point A',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LiquidGlassButton(
                    onTap: ctrl.setLoopPointB,
                    child: Center(
                      child: Text(
                        state.loopPointB != null
                            ? 'B: ${formatDuration(state.loopPointB!)}'
                            : 'Set Point B',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: ctrl.clearAbLoop,
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Android Hardware Equalizer'),
              value: state.eqEnabled,
              onChanged: ctrl.setEqualizerEnabled,
            ),
          ],
        ),
      ),
    );
  }
}

/// 4. Sleep Timer Sheet
void showSleepTimerSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SleepTimerSheet(),
  );
}

class _SleepTimerSheet extends ConsumerWidget {
  const _SleepTimerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playerControllerProvider);
    final ctrl = ref.read(playerControllerProvider.notifier);

    return LiquidGlassSurface(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      style: LiquidGlassStyle.prominent,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sleep Timer (Fade-Out)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [10, 15, 30, 45, 60].map((min) {
              return LiquidGlassButton(
                onTap: () {
                  ctrl.startSleepTimer(Duration(minutes: min));
                  Navigator.pop(context);
                },
                child: Text('$min Menit'),
              );
            }).toList(),
          ),
          if (state.sleepTimerRemaining != null) ...[
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: () {
                ctrl.cancelSleepTimer();
                Navigator.pop(context);
              },
              icon: const Icon(Icons.timer_off_rounded, color: Colors.redAccent),
              label: Text(
                'Matikan Timer (${formatDuration(state.sleepTimerRemaining!)})',
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 5. High-Contrast Liquid Glass Driving Mode
class DrivingModeScreen extends ConsumerWidget {
  const DrivingModeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playerControllerProvider);
    final track = state.currentTrack;

    return Scaffold(
      body: AmbientMeshBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.directions_car_rounded, size: 28),
                    const SizedBox(width: 10),
                    const Text(
                      'Driving Mode',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    LiquidGlassButton(
                      onTap: () => Navigator.pop(context),
                      child: const Text('Keluar'),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  track?.title ?? 'Tidak ada lagu',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  track?.artist ?? '',
                  style: const TextStyle(fontSize: 18, color: Colors.white70),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: LiquidGlassButton(
                        borderRadius: BorderRadius.circular(28),
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        onTap: () => ref
                            .read(playerControllerProvider.notifier)
                            .previousTrack(),
                        child: const Icon(Icons.skip_previous_rounded, size: 46),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 2,
                      child: LiquidGlassButton(
                        chromatic: true,
                        borderRadius: BorderRadius.circular(28),
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        onTap: () => ref
                            .read(playerControllerProvider.notifier)
                            .togglePlayPause(),
                        child: Icon(
                          state.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 54,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: LiquidGlassButton(
                        borderRadius: BorderRadius.circular(28),
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        onTap: () => ref
                            .read(playerControllerProvider.notifier)
                            .nextTrack(),
                        child: const Icon(Icons.skip_next_rounded, size: 46),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
