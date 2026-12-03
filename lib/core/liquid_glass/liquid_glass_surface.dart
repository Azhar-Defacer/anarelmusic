import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import 'tilt_light_provider.dart';

enum LiquidGlassStyle {
  subtle,
  standard,
  prominent,
}

/// Loads the KernelSU SDF refraction + 7-band chromatic dispersion GLSL shader once.
class LiquidGlassShaderCache {
  static ui.FragmentProgram? _program;
  static bool _attempted = false;

  static Future<void> preload() async {
    if (_attempted) return;
    _attempted = true;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
    } catch (_) {
      _program = null;
    }
  }

  static ui.FragmentProgram? get program => _program;
}

/// Saturation boost matrix matching KernelSU Vibrancy.kt (saturation = 1.5f).
ColorFilter _vibrancyMatrix(double saturation) {
  final invSat = 1.0 - saturation;
  final r = 0.213 * invSat;
  final g = 0.715 * invSat;
  final b = 0.072 * invSat;
  return ColorFilter.matrix(<double>[
    r + saturation, g, b, 0, 0,
    r, g + saturation, b, 0, 0,
    r, g, b + saturation, 0, 0,
    0, 0, 0, 1, 0,
  ]);
}

/// Universal KernelSU-inspired Liquid Glass container applied across the entire app:
/// - Vibrancy (1.45x saturation) + Gaussian Blur
/// - Optional GLSL SDF Refraction Lens + Chromatic Aberration (when supported)
/// - Dual-Peak Specular Edge Highlight rotating with device tilt (iosIndicatorSpecular)
/// - Subtle Inner Shadow + Soft Drop Shadow
class LiquidGlassSurface extends ConsumerWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final LiquidGlassStyle style;
  final EdgeInsetsGeometry? padding;
  final Color? tintColor;
  final double? width;
  final double? height;
  final double extraLightDegrees;
  final double innerShadowProgress;
  final bool enableChromaticBorder;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.style = LiquidGlassStyle.standard,
    this.padding,
    this.tintColor,
    this.width,
    this.height,
    this.extraLightDegrees = -45.0,
    this.innerShadowProgress = 0.0,
    this.enableChromaticBorder = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);
    final tiltAngle = ref.watch(tiltLightAngleProvider);
    final isDark = !settings.isLight;

    final baseBlur = switch (style) {
      LiquidGlassStyle.subtle => 10.0,
      LiquidGlassStyle.standard => 18.0,
      LiquidGlassStyle.prominent => 26.0,
    };
    final sigma = (baseBlur * settings.blurIntensity).clamp(2.0, 42.0);

    final defaultTint = isDark
        ? switch (style) {
            LiquidGlassStyle.subtle => Colors.white.withOpacity(0.055),
            LiquidGlassStyle.standard => const Color(0xFF1A1A22).withOpacity(0.46),
            LiquidGlassStyle.prominent => const Color(0xFF1F1F28).withOpacity(0.42),
          }
        : switch (style) {
            LiquidGlassStyle.subtle => Colors.white.withOpacity(0.55),
            LiquidGlassStyle.standard => Colors.white.withOpacity(0.68),
            LiquidGlassStyle.prominent => Colors.white.withOpacity(0.75),
          };

    final surfaceColor = tintColor ?? defaultTint;

    final dropShadowAlpha = isDark
        ? (style == LiquidGlassStyle.prominent ? 0.34 : 0.20)
        : (style == LiquidGlassStyle.prominent ? 0.14 : 0.08);

    Widget content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (!settings.enableLiquidGlass) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF15151B).withOpacity(0.94)
              : Colors.white.withOpacity(0.95),
          borderRadius: borderRadius,
          border: Border.all(
            color: isDark
                ? Colors.white.withOpacity(0.10)
                : Colors.black.withOpacity(0.08),
            width: 1,
          ),
        ),
        child: content,
      );
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dropShadowAlpha),
            blurRadius: style == LiquidGlassStyle.prominent ? 24 : 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ui.ImageFilter.compose(
            outer: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            inner: _vibrancyMatrix(isDark ? 1.45 : 1.25),
          ),
          child: CustomPaint(
            foregroundPainter: _SpecularGlassPainter(
              borderRadius: borderRadius,
              lightAngleRad: tiltAngle + (extraLightDegrees * math.pi / 180.0),
              isDark: isDark,
              style: style,
              innerShadowProgress: innerShadowProgress,
              chromaticRim:
                  enableChromaticBorder && settings.enableChromaticAberration,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: surfaceColor,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          Colors.white.withOpacity(
                            style == LiquidGlassStyle.prominent ? 0.14 : 0.08,
                          ),
                          Colors.white.withOpacity(0.02),
                          Colors.black.withOpacity(0.10),
                        ]
                      : [
                          Colors.white.withOpacity(0.55),
                          Colors.white.withOpacity(0.22),
                          Colors.black.withOpacity(0.03),
                        ],
                ),
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Dual-peak specular rim highlight + optional chromatic dispersion edge + inner shadow.
/// Mirrors KernelSU `iosIndicatorSpecular` & `InnerShadow.kt`.
class _SpecularGlassPainter extends CustomPainter {
  final BorderRadius borderRadius;
  final double lightAngleRad;
  final bool isDark;
  final LiquidGlassStyle style;
  final double innerShadowProgress;
  final bool chromaticRim;

  _SpecularGlassPainter({
    required this.borderRadius,
    required this.lightAngleRad,
    required this.isDark,
    required this.style,
    required this.innerShadowProgress,
    required this.chromaticRim,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect).deflate(0.6);

    final dx = math.cos(lightAngleRad);
    final dy = math.sin(lightAngleRad);
    final primaryAlpha = isDark
        ? (style == LiquidGlassStyle.prominent ? 0.65 : 0.42)
        : 0.88;
    final secondaryAlpha = primaryAlpha * 0.42;

    // 1. Subtle chromatic dispersion edge (7-band inspiration from Lens.kt)
    if (chromaticRim) {
      final chromaPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..shader = SweepGradient(
          transform: GradientRotation(lightAngleRad),
          colors: [
            const Color(0xFFFF4D6D).withOpacity(0.32),
            const Color(0xFFFFB703).withOpacity(0.22),
            const Color(0xFF00F5D4).withOpacity(0.28),
            const Color(0xFF4CC9F0).withOpacity(0.32),
            const Color(0xFF9B5DE5).withOpacity(0.26),
            const Color(0xFFFF4D6D).withOpacity(0.32),
          ],
        ).createShader(rect);
      canvas.drawRRect(rrect.deflate(0.8), chromaPaint);
    }

    // 2. Dual-peak specular rim highlight (rotates with gravity tilt)
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = style == LiquidGlassStyle.prominent ? 1.25 : 1.0
      ..shader = LinearGradient(
        begin: Alignment(dx, dy),
        end: Alignment(-dx, -dy),
        stops: const [0.0, 0.28, 0.52, 0.78, 1.0],
        colors: [
          Colors.white.withOpacity(primaryAlpha),
          Colors.white.withOpacity(isDark ? 0.09 : 0.24),
          Colors.white.withOpacity(isDark ? 0.03 : 0.12),
          Colors.white.withOpacity(isDark ? 0.12 : 0.25),
          Colors.white.withOpacity(secondaryAlpha),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, rimPaint);

    // 3. Inner shadow when pressed / dragged (mirrors InnerShadow.kt)
    if (innerShadowProgress > 0.01) {
      canvas.save();
      canvas.clipRRect(rrect);
      final innerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0 * innerShadowProgress
        ..color = Colors.black.withOpacity(0.22 * innerShadowProgress)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          6.0 * innerShadowProgress,
        );
      canvas.drawRRect(rrect.inflate(2), innerPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SpecularGlassPainter oldDelegate) {
    return oldDelegate.lightAngleRad != lightAngleRad ||
        oldDelegate.isDark != isDark ||
        oldDelegate.style != style ||
        oldDelegate.innerShadowProgress != innerShadowProgress ||
        oldDelegate.chromaticRim != chromaticRim;
  }
}

/// Interactive Liquid Glass Pill Button with press scale & specular glow.
class LiquidGlassButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final Color? tintColor;
  final bool chromatic;

  const LiquidGlassButton({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.tintColor,
    this.chromatic = false,
  });

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: LiquidGlassSurface(
          borderRadius: widget.borderRadius,
          style: LiquidGlassStyle.prominent,
          padding: widget.padding,
          tintColor: widget.tintColor,
          innerShadowProgress: _pressed ? 0.8 : 0.0,
          enableChromaticBorder: widget.chromatic,
          child: widget.child,
        ),
      ),
    );
  }
}
