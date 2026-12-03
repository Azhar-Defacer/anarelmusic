import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../data/api/ytmusic_client.dart';
import '../../data/models/music_models.dart';
import '../player/player_controller.dart';
import 'iphone_music_card.dart';
import 'subject_segmentation_service.dart';

class LiveDepthBackgroundConfig {
  final String originalImagePath;
  final Uint8List? subjectCutoutBytes;
  final Offset cardOffset;
  final double cardScale;
  final double tiltY;
  final double tiltZ;
  final IPhoneCardTheme cardTheme;
  final bool showSparkles;

  const LiveDepthBackgroundConfig({
    required this.originalImagePath,
    this.subjectCutoutBytes,
    this.cardOffset = const Offset(0, -110),
    this.cardScale = 0.95,
    this.tiltY = 0.14,
    this.tiltZ = -0.06,
    this.cardTheme = IPhoneCardTheme.darkGlass,
    this.showSparkles = true,
  });
}

/// Optional live depth wallpaper applied to FullPlayerScreen!
final liveDepthThemeProvider = StateProvider<LiveDepthBackgroundConfig?>((ref) => null);

class _CardSlot {
  MusicTrack track;
  Offset offset;
  double scale;
  double tiltY;
  double tiltZ;
  double progress;

  _CardSlot({
    required this.track,
    required this.offset,
    this.scale = 0.86,
    this.tiltY = 0.16,
    this.tiltZ = -0.07,
    this.progress = 0.35,
  });
}

/// Depth Music Poster Studio:
/// 1. Pick photo from gallery/camera
/// 2. Auto-segment subject on-device via Google ML Kit (keeps original background!)
/// 3. Place 1 or 2 interactive iPhone-style Liquid Glass Music Cards BEHIND the character
/// 4. Export HD PNG to Gallery / IG Story / WhatsApp, or set as Live Depth Now Playing!
class DepthStudioScreen extends ConsumerStatefulWidget {
  const DepthStudioScreen({super.key});

  @override
  ConsumerState<DepthStudioScreen> createState() => _DepthStudioScreenState();
}

class _DepthStudioScreenState extends ConsumerState<DepthStudioScreen> {
  final _picker = ImagePicker();
  final _segmenter = SubjectSegmentationService();
  final _canvasKey = GlobalKey();

  File? _photoFile;
  Uint8List? _cutoutBytes;
  bool _isSegmenting = false;
  bool _isExporting = false;
  bool _depthEnabled = true;
  bool _dualCard = true;
  bool _showSparkles = true;
  bool _showAuraGlow = true;
  IPhoneCardTheme _cardTheme = IPhoneCardTheme.darkGlass;
  int _selectedSlot = 0;

  late List<_CardSlot> _slots;

  @override
  void initState() {
    super.initState();
    final current = ref.read(playerControllerProvider).currentTrack;
    final queue = ref.read(playerControllerProvider).queue;
    final track1 = current ??
        const MusicTrack(
          id: 'demo1',
          title: 'Jatuh Suka',
          artist: 'Tulus',
          durationSeconds: 235,
        );
    final track2 = queue.length > 1
        ? queue[1]
        : const MusicTrack(
            id: 'demo2',
            title: 'Secukupnya',
            artist: 'Hindia',
            durationSeconds: 205,
          );
    _slots = [
      _CardSlot(
        track: track1,
        offset: const Offset(-88, -120),
        scale: 0.82,
        tiltY: 0.22,
        tiltZ: -0.08,
        progress: 0.34,
      ),
      _CardSlot(
        track: track2,
        offset: const Offset(92, -135),
        scale: 0.82,
        tiltY: -0.22,
        tiltZ: 0.08,
        progress: 0.56,
      ),
    ];
  }

  @override
  void dispose() {
    _segmenter.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
    );
    if (picked == null) return;
    final file = File(picked.path);
    setState(() {
      _photoFile = file;
      _cutoutBytes = null;
      _isSegmenting = true;
    });

    try {
      final cutout = await _segmenter.extractSubjectCutout(file);
      if (mounted) {
        setState(() {
          _cutoutBytes = cutout;
          _isSegmenting = false;
        });
        if (cutout == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Subjek tidak terdeteksi otomatis. Kartu tetap bisa diatur di atas foto.',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSegmenting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Segmentasi gagal: $e')),
        );
      }
    }
  }

  Future<void> _pickSongForSlot(int slotIndex) async {
    final ctrl = TextEditingController();
    List<MusicTrack> results = ref.read(playerControllerProvider).queue;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: LiquidGlassSurface(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                style: LiquidGlassStyle.prominent,
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: MediaQuery.of(ctx).size.height * 0.62,
                  child: Column(
                    children: [
                      Text(
                        'Pilih Lagu untuk Kartu ${slotIndex + 1}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: ctrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Cari lagu di YouTube Music...',
                          hintStyle: const TextStyle(color: Colors.white54),
                          prefixIcon: const Icon(Icons.search_rounded, color: Colors.white70),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.08),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (q) async {
                          final found = await ref
                              .read(ytMusicClientProvider)
                              .search(q, filter: 'songs');
                          setModalState(() => results = found);
                        },
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView.builder(
                          itemCount: results.length,
                          itemBuilder: (_, i) {
                            final t = results[i];
                            return ListTile(
                              title: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white),
                              ),
                              subtitle: Text(
                                t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white60),
                              ),
                              trailing: const Icon(Icons.check_circle_outline,
                                  color: Colors.white70),
                              onTap: () {
                                setState(() {
                                  _slots[slotIndex].track = t;
                                });
                                Navigator.pop(ctx);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<File?> _renderPosterToFile() async {
    final boundary = _canvasKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final dir = await getTemporaryDirectory();
    final outFile = File(
      p.join(dir.path, 'anarel_depth_${DateTime.now().millisecondsSinceEpoch}.png'),
    );
    await outFile.writeAsBytes(byteData.buffer.asUint8List());
    return outFile;
  }

  Future<void> _saveToGallery() async {
    if (_photoFile == null) return;
    setState(() => _isExporting = true);
    try {
      final file = await _renderPosterToFile();
      if (file != null) {
        await Gal.putImage(file.path);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Poster Depth HD tersimpan di Galeri!')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _sharePoster() async {
    if (_photoFile == null) return;
    setState(() => _isExporting = true);
    try {
      final file = await _renderPosterToFile();
      if (file != null) {
        await Share.shareXFiles(
          [XFile(file.path)],
          text: 'Created with AnarelMusic Depth Studio',
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _applyAsLiveDepthPlayer() {
    if (_photoFile == null) return;
    final slot = _slots[0];
    ref.read(liveDepthThemeProvider.notifier).state = LiveDepthBackgroundConfig(
      originalImagePath: _photoFile!.path,
      subjectCutoutBytes: _depthEnabled ? _cutoutBytes : null,
      cardOffset: slot.offset,
      cardScale: slot.scale,
      tiltY: slot.tiltY,
      tiltZ: slot.tiltZ,
      cardTheme: _cardTheme,
      showSparkles: _showSparkles,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Live Depth Now Playing aktif! Buka Full Player untuk melihatnya.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeSlot = _slots[_selectedSlot.clamp(0, _dualCard ? 1 : 0)];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Depth Music Studio'),
        actions: [
          if (_photoFile != null)
            IconButton(
              icon: const Icon(Icons.wallpaper_rounded),
              tooltip: 'Jadikan Live Depth Player',
              onPressed: _applyAsLiveDepthPlayer,
            ),
          if (_photoFile != null)
            IconButton(
              icon: _isExporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_alt_rounded),
              tooltip: 'Simpan ke Galeri',
              onPressed: _isExporting ? null : _saveToGallery,
            ),
          if (_photoFile != null)
            IconButton(
              icon: const Icon(Icons.share_rounded),
              tooltip: 'Share IG Story / WA',
              onPressed: _isExporting ? null : _sharePoster,
            ),
        ],
      ),
      body: Column(
        children: [
          // 3-LAYER DEPTH CANVAS
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: RepaintBoundary(
                      key: _canvasKey,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // LAYER 1: Original Photo (Background intact!)
                          if (_photoFile != null)
                            Image.file(_photoFile!, fit: BoxFit.cover)
                          else
                            GestureDetector(
                              onTap: _pickPhoto,
                              child: LiquidGlassSurface(
                                borderRadius: BorderRadius.circular(28),
                                style: LiquidGlassStyle.standard,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: const [
                                    Icon(
                                      Icons.add_photo_alternate_rounded,
                                      size: 56,
                                      color: Colors.white70,
                                    ),
                                    SizedBox(height: 12),
                                    Text(
                                      'Tap untuk Pilih Foto',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(height: 6),
                                    Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 24),
                                      child: Text(
                                        'Subjek otomatis dipotong on-device agar kartu player iPhone masuk ke belakang karakter!',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.white60,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                          // Optional subtle purple/crimson subject aura behind cutout
                          if (_photoFile != null && _showAuraGlow && _cutoutBytes != null)
                            IgnorePointer(
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    colors: [
                                      const Color(0xFFA855F7).withOpacity(0.28),
                                      Colors.transparent,
                                    ],
                                    radius: 0.65,
                                  ),
                                ),
                              ),
                            ),

                          // LAYER 2: Floating 3D iPhone Music Cards (BEHIND subject!)
                          if (_photoFile != null)
                            ...List.generate(_dualCard ? 2 : 1, (idx) {
                              final slot = _slots[idx];
                              return Center(
                                child: Transform.translate(
                                  offset: slot.offset,
                                  child: Transform.scale(
                                    scale: slot.scale,
                                    child: GestureDetector(
                                      onTap: () => setState(() => _selectedSlot = idx),
                                      onPanUpdate: (d) {
                                        setState(() {
                                          _selectedSlot = idx;
                                          slot.offset += d.delta;
                                        });
                                      },
                                      child: IPhoneMusicCard(
                                        track: slot.track,
                                        progress: slot.progress,
                                        cardTheme: _cardTheme,
                                        tiltY: slot.tiltY,
                                        tiltZ: slot.tiltZ,
                                        showSparkles: _showSparkles,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),

                          // LAYER 3: Foreground Subject Cutout (ON TOP of music cards!)
                          if (_photoFile != null &&
                              _depthEnabled &&
                              _cutoutBytes != null)
                            IgnorePointer(
                              child: Image.memory(
                                _cutoutBytes!,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                              ),
                            ),

                          // Segmentation Loading Overlay
                          if (_isSegmenting)
                            Container(
                              color: Colors.black54,
                              child: const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(color: Colors.white),
                                    SizedBox(height: 12),
                                    Text(
                                      'Memisahkan karakter (Auto Depth)...',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // LIQUID GLASS EDITOR CONTROLS
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            child: LiquidGlassSurface(
              borderRadius: BorderRadius.circular(24),
              style: LiquidGlassStyle.prominent,
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _MiniChip(
                          label: _photoFile == null ? 'Pilih Foto' : 'Ganti Foto',
                          icon: Icons.photo_library_rounded,
                          onTap: _pickPhoto,
                        ),
                        const SizedBox(width: 8),
                        _MiniChip(
                          label: 'Lagu ${_selectedSlot + 1}',
                          icon: Icons.music_note_rounded,
                          onTap: () => _pickSongForSlot(_selectedSlot),
                        ),
                        const SizedBox(width: 8),
                        _MiniChip(
                          label: _dualCard ? '2 Kartu' : '1 Kartu',
                          icon: Icons.style_rounded,
                          active: _dualCard,
                          onTap: () => setState(() {
                            _dualCard = !_dualCard;
                            if (!_dualCard) _selectedSlot = 0;
                          }),
                        ),
                        const SizedBox(width: 8),
                        _MiniChip(
                          label: 'Depth',
                          icon: Icons.layers_rounded,
                          active: _depthEnabled,
                          onTap: () =>
                              setState(() => _depthEnabled = !_depthEnabled),
                        ),
                        const SizedBox(width: 8),
                        _MiniChip(
                          label: 'Sparkle',
                          icon: Icons.auto_awesome,
                          active: _showSparkles,
                          onTap: () =>
                              setState(() => _showSparkles = !_showSparkles),
                        ),
                        const SizedBox(width: 8),
                        _MiniChip(
                          label: _cardTheme.name,
                          icon: Icons.palette_rounded,
                          onTap: () {
                            final next = (_cardTheme.index + 1) %
                                IPhoneCardTheme.values.length;
                            setState(
                                () => _cardTheme = IPhoneCardTheme.values[next]);
                          },
                        ),
                      ],
                    ),
                  ),
                  if (_photoFile != null) ...[
                    const SizedBox(height: 8),
                    if (_dualCard)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ChoiceChip(
                            label: const Text('Kartu Kiri (1)'),
                            selected: _selectedSlot == 0,
                            onSelected: (_) => setState(() => _selectedSlot = 0),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Kartu Kanan (2)'),
                            selected: _selectedSlot == 1,
                            onSelected: (_) => setState(() => _selectedSlot = 1),
                          ),
                        ],
                      ),
                    Row(
                      children: [
                        const Text('Size', style: TextStyle(fontSize: 11, color: Colors.white70)),
                        Expanded(
                          child: Slider(
                            value: activeSlot.scale,
                            min: 0.45,
                            max: 1.25,
                            onChanged: (v) => setState(() => activeSlot.scale = v),
                          ),
                        ),
                        const Text('3D Tilt', style: TextStyle(fontSize: 11, color: Colors.white70)),
                        Expanded(
                          child: Slider(
                            value: activeSlot.tiltY,
                            min: -0.45,
                            max: 0.45,
                            onChanged: (v) => setState(() => activeSlot.tiltY = v),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Text('Rotate', style: TextStyle(fontSize: 11, color: Colors.white70)),
                        Expanded(
                          child: Slider(
                            value: activeSlot.tiltZ,
                            min: -0.35,
                            max: 0.35,
                            onChanged: (v) => setState(() => activeSlot.tiltZ = v),
                          ),
                        ),
                        const Text('Time', style: TextStyle(fontSize: 11, color: Colors.white70)),
                        Expanded(
                          child: Slider(
                            value: activeSlot.progress,
                            min: 0.05,
                            max: 0.95,
                            onChanged: (v) => setState(() => activeSlot.progress = v),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _MiniChip({
    required this.label,
    required this.icon,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: active ? accent.withOpacity(0.28) : Colors.white.withOpacity(0.08),
          border: Border.all(
            color: active ? accent : Colors.white.withOpacity(0.18),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
