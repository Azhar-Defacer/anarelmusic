import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/liquid_glass/ambient_mesh_background.dart';
import '../../core/liquid_glass/liquid_glass_surface.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/music_models.dart';
import '../downloads/download_manager.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);
    final notifier = ref.read(glassSettingsProvider.notifier);
    final dlState = ref.watch(downloadManagerProvider);

    return Scaffold(
      body: AmbientMeshBackground(
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              const SliverAppBar(
                floating: true,
                title: Text('Liquid Glass Studio & Settings'),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // LIQUID GLASS CUSTOMIZATION STUDIO
                    LiquidGlassSurface(
                      borderRadius: BorderRadius.circular(24),
                      style: LiquidGlassStyle.prominent,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Liquid Glass Optics (KernelSU Style)',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Enable Liquid Glass'),
                            subtitle: const Text(
                              'Matikan untuk mode Battery Saver di HP spek rendah',
                            ),
                            value: settings.enableLiquidGlass,
                            onChanged: (v) => notifier.update(
                              settings.copyWith(enableLiquidGlass: v),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Chromatic Aberration Rim'),
                            subtitle: const Text(
                              'Dispersi warna tepi kaca pada navbar & elemen aktif',
                            ),
                            value: settings.enableChromaticAberration,
                            onChanged: (v) => notifier.update(
                              settings.copyWith(enableChromaticAberration: v),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Gyroscope Tilt Specular Light'),
                            subtitle: const Text(
                              'Pantulan cahaya kaca bergerak mengikuti kemiringan HP',
                            ),
                            value: settings.enableTiltHighlight,
                            onChanged: (v) => notifier.update(
                              settings.copyWith(enableTiltHighlight: v),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Blur Intensity'),
                              Text('${(settings.blurIntensity * 100).round()}%'),
                            ],
                          ),
                          Slider(
                            value: settings.blurIntensity,
                            min: 0.4,
                            max: 1.8,
                            onChanged: (v) => notifier.update(
                              settings.copyWith(blurIntensity: v),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text('Theme Preset',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const [
                              (AppThemePreset.dynamicArtwork, 'Dynamic Art'),
                              (AppThemePreset.obsidianCrimson, 'Obsidian Red'),
                              (AppThemePreset.amoledBlack, 'AMOLED'),
                              (AppThemePreset.pureFrostLight, 'Frost Light'),
                            ].map((pair) {
                              return ChoiceChip(
                                label: Text(pair.$2),
                                selected: settings.themePreset == pair.$1,
                                onSelected: (_) => notifier.update(
                                  settings.copyWith(themePreset: pair.$1),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // DOWNLOAD & OFFLINE SETTINGS
                    LiquidGlassSurface(
                      borderRadius: BorderRadius.circular(24),
                      style: LiquidGlassStyle.standard,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Offline & Download Manager',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Offline Mode'),
                            subtitle: const Text(
                              'Hanya tampilkan & putar lagu yang sudah diunduh',
                            ),
                            value: settings.offlineMode,
                            onChanged: (v) => notifier.update(
                              settings.copyWith(offlineMode: v),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Download via Wi-Fi Only'),
                            value: settings.wifiOnlyDownload,
                            onChanged: (v) => notifier.update(
                              settings.copyWith(wifiOnlyDownload: v),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text('Kualitas Audio Stream & Download'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: const [
                              ('high', 'High (Best)'),
                              ('medium', 'Medium'),
                              ('low', 'Low (Hemat)'),
                            ].map((pair) {
                              return ChoiceChip(
                                label: Text(pair.$2),
                                selected: settings.downloadQuality == pair.$1,
                                onSelected: (_) => notifier.update(
                                  settings.copyWith(downloadQuality: pair.$1),
                                ),
                              );
                            }).toList(),
                          ),
                          const Divider(height: 24, color: Colors.white12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Offline Storage: ${formatBytes(dlState.totalBytes)}',
                                style: const TextStyle(color: Colors.white70),
                              ),
                              if (dlState.downloadedTracks.isNotEmpty)
                                TextButton(
                                  onPressed: () => ref
                                      .read(downloadManagerProvider.notifier)
                                      .clearAllDownloads(),
                                  child: const Text(
                                    'Hapus Semua',
                                    style: TextStyle(color: Colors.redAccent),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ABOUT
                    LiquidGlassSurface(
                      borderRadius: BorderRadius.circular(24),
                      style: LiquidGlassStyle.subtle,
                      padding: const EdgeInsets.all(16),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AnarelMusic Flutter · Liquid Glass Edition',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Powered by YouTube Music InnerTube, Spotify Public Importer, Google ML Kit Depth Studio & KernelSU Liquid Glass Optics.',
                            style: TextStyle(fontSize: 12, color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
