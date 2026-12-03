import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemePreset {
  dynamicArtwork,
  obsidianCrimson,
  amoledBlack,
  pureFrostLight,
}

class GlassSettings {
  final bool enableLiquidGlass;
  final bool enableChromaticAberration;
  final bool enableTiltHighlight;
  final double blurIntensity; // 0.5 to 2.0
  final double refractionStrength; // 0.5 to 1.5
  final AppThemePreset themePreset;
  final String regionCode; // ID, US, JP, GB, KR
  final String downloadQuality; // high, medium, low
  final bool wifiOnlyDownload;
  final bool offlineMode;
  final int crossfadeSeconds;
  final String spotifyClientId;

  const GlassSettings({
    this.enableLiquidGlass = true,
    this.enableChromaticAberration = true,
    this.enableTiltHighlight = true,
    this.blurIntensity = 1.0,
    this.refractionStrength = 1.0,
    this.themePreset = AppThemePreset.dynamicArtwork,
    this.regionCode = 'ID',
    this.downloadQuality = 'high',
    this.wifiOnlyDownload = false,
    this.offlineMode = false,
    this.crossfadeSeconds = 0,
    this.spotifyClientId = 'd80ec61bbd6a474286b8cceb4d30f7b6',
  });

  bool get isLight => themePreset == AppThemePreset.pureFrostLight;

  GlassSettings copyWith({
    bool? enableLiquidGlass,
    bool? enableChromaticAberration,
    bool? enableTiltHighlight,
    double? blurIntensity,
    double? refractionStrength,
    AppThemePreset? themePreset,
    String? regionCode,
    String? downloadQuality,
    bool? wifiOnlyDownload,
    bool? offlineMode,
    int? crossfadeSeconds,
    String? spotifyClientId,
  }) {
    return GlassSettings(
      enableLiquidGlass: enableLiquidGlass ?? this.enableLiquidGlass,
      enableChromaticAberration:
          enableChromaticAberration ?? this.enableChromaticAberration,
      enableTiltHighlight: enableTiltHighlight ?? this.enableTiltHighlight,
      blurIntensity: blurIntensity ?? this.blurIntensity,
      refractionStrength: refractionStrength ?? this.refractionStrength,
      themePreset: themePreset ?? this.themePreset,
      regionCode: regionCode ?? this.regionCode,
      downloadQuality: downloadQuality ?? this.downloadQuality,
      wifiOnlyDownload: wifiOnlyDownload ?? this.wifiOnlyDownload,
      offlineMode: offlineMode ?? this.offlineMode,
      crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
      spotifyClientId: spotifyClientId ?? this.spotifyClientId,
    );
  }
}

class GlassSettingsNotifier extends StateNotifier<GlassSettings> {
  GlassSettingsNotifier() : super(const GlassSettings()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final presetIdx = prefs.getInt('theme_preset') ?? 0;
    state = state.copyWith(
      enableLiquidGlass: prefs.getBool('enable_liquid_glass') ?? true,
      enableChromaticAberration: prefs.getBool('enable_chromatic') ?? true,
      enableTiltHighlight: prefs.getBool('enable_tilt') ?? true,
      blurIntensity: prefs.getDouble('blur_intensity') ?? 1.0,
      refractionStrength: prefs.getDouble('refraction_strength') ?? 1.0,
      themePreset: AppThemePreset.values[
          presetIdx.clamp(0, AppThemePreset.values.length - 1)],
      regionCode: prefs.getString('region_code') ?? 'ID',
      downloadQuality: prefs.getString('download_quality') ?? 'high',
      wifiOnlyDownload: prefs.getBool('wifi_only_download') ?? false,
      offlineMode: prefs.getBool('offline_mode') ?? false,
      crossfadeSeconds: prefs.getInt('crossfade_seconds') ?? 0,
      spotifyClientId: prefs.getString('spotify_client_id') ??
          'd80ec61bbd6a474286b8cceb4d30f7b6',
    );
  }

  Future<void> update(GlassSettings next) async {
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('enable_liquid_glass', next.enableLiquidGlass);
    await prefs.setBool('enable_chromatic', next.enableChromaticAberration);
    await prefs.setBool('enable_tilt', next.enableTiltHighlight);
    await prefs.setDouble('blur_intensity', next.blurIntensity);
    await prefs.setDouble('refraction_strength', next.refractionStrength);
    await prefs.setInt('theme_preset', next.themePreset.index);
    await prefs.setString('region_code', next.regionCode);
    await prefs.setString('download_quality', next.downloadQuality);
    await prefs.setBool('wifi_only_download', next.wifiOnlyDownload);
    await prefs.setBool('offline_mode', next.offlineMode);
    await prefs.setInt('crossfade_seconds', next.crossfadeSeconds);
    await prefs.setString('spotify_client_id', next.spotifyClientId);
  }
}

final glassSettingsProvider =
    StateNotifierProvider<GlassSettingsNotifier, GlassSettings>(
  (ref) => GlassSettingsNotifier(),
);

class AppTheme {
  static const Color crimson = Color(0xFFFF2828);
  static const Color obsidian = Color(0xFF08080B);
  static const Color frostLight = Color(0xFFF2F4F8);

  static ThemeData buildTheme(GlassSettings settings, Color accentColor) {
    final isLight = settings.isLight;
    final brightness = isLight ? Brightness.light : Brightness.dark;
    final bg = isLight
        ? frostLight
        : settings.themePreset == AppThemePreset.amoledBlack
            ? Colors.black
            : obsidian;

    final baseText = isLight
        ? GoogleFonts.plusJakartaSansTextTheme(ThemeData.light().textTheme)
        : GoogleFonts.plusJakartaSansTextTheme(ThemeData.dark().textTheme);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accentColor,
        brightness: brightness,
        primary: accentColor,
        surface: bg,
      ),
      textTheme: baseText.copyWith(
        displaySmall: GoogleFonts.outfit(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: isLight ? Colors.black87 : Colors.white,
        ),
        headlineMedium: GoogleFonts.outfit(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: isLight ? Colors.black87 : Colors.white,
        ),
        headlineSmall: GoogleFonts.outfit(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: isLight ? Colors.black87 : Colors.white,
        ),
        titleLarge: GoogleFonts.outfit(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: isLight ? Colors.black87 : Colors.white,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
    );
  }
}
