import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';

/// Holds dynamic ambient palette derived from the currently playing track's artwork.
final ambientPaletteProvider = StateProvider<List<Color>>((ref) {
  return const [
    Color(0xFFFF2828),
    Color(0xFF4F46E5),
    Color(0xFF0EA5E9),
  ];
});

/// Smoothly breathing ambient mesh background so Liquid Glass blur & specular edges
/// have rich depth and color contrast behind every screen.
class AmbientMeshBackground extends ConsumerStatefulWidget {
  final Widget child;
  const AmbientMeshBackground({super.key, required this.child});

  @override
  ConsumerState<AmbientMeshBackground> createState() =>
      _AmbientMeshBackgroundState();
}

class _AmbientMeshBackgroundState extends ConsumerState<AmbientMeshBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(glassSettingsProvider);
    final palette = ref.watch(ambientPaletteProvider);

    final isLight = settings.isLight;
    final isAmoled = settings.themePreset == AppThemePreset.amoledBlack;
    final isObsidian = settings.themePreset == AppThemePreset.obsidianCrimson;

    final c1 = isObsidian
        ? const Color(0xFFFF2828)
        : palette.isNotEmpty
            ? palette[0]
            : const Color(0xFFFF2828);
    final c2 = isObsidian
        ? const Color(0xFF52525B)
        : palette.length > 1
            ? palette[1]
            : const Color(0xFF6366F1);
    final c3 = isObsidian
        ? const Color(0xFF27272A)
        : palette.length > 2
            ? palette[2]
            : const Color(0xFF0EA5E9);

    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: isLight
                ? AppTheme.frostLight
                : isAmoled
                    ? Colors.black
                    : AppTheme.obsidian,
          ),
        ),
        if (!isAmoled)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final t = _ctrl.value * 2 * math.pi;
                return CustomPaint(
                  painter: _MeshOrbsPainter(
                    t: t,
                    c1: c1,
                    c2: c2,
                    c3: c3,
                    isLight: isLight,
                  ),
                );
              },
            ),
          ),
        widget.child,
      ],
    );
  }
}

class _MeshOrbsPainter extends CustomPainter {
  final double t;
  final Color c1;
  final Color c2;
  final Color c3;
  final bool isLight;

  _MeshOrbsPainter({
    required this.t,
    required this.c1,
    required this.c2,
    required this.c3,
    required this.isLight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = isLight ? 0.24 : 0.28;
    _drawOrb(
      canvas,
      Offset(
        size.width * (0.25 + 0.12 * math.cos(t)),
        size.height * (0.18 + 0.08 * math.sin(t)),
      ),
      size.width * 0.72,
      c1.withOpacity(opacity),
    );
    _drawOrb(
      canvas,
      Offset(
        size.width * (0.82 + 0.10 * math.sin(t * 0.8)),
        size.height * (0.48 + 0.12 * math.cos(t * 0.8)),
      ),
      size.width * 0.68,
      c2.withOpacity(opacity * 0.9),
    );
    _drawOrb(
      canvas,
      Offset(
        size.width * (0.30 + 0.14 * math.sin(t * 0.6 + 1.4)),
        size.height * (0.85 + 0.08 * math.cos(t * 0.6)),
      ),
      size.width * 0.70,
      c3.withOpacity(opacity * 0.75),
    );
  }

  void _drawOrb(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withOpacity(0.0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _MeshOrbsPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.c1 != c1 ||
      oldDelegate.c2 != c2 ||
      oldDelegate.c3 != c3 ||
      oldDelegate.isLight != isLight;
}
