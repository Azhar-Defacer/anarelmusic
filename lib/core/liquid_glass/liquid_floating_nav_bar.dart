import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import 'liquid_glass_surface.dart';

class LiquidNavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const LiquidNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

/// Faithful Flutter port of KernelSU-main `FloatingBottomBar.kt` (IosLiquidGlassNavigationBar):
/// - Capsule Liquid Glass pill container (height 64, padding 4)
/// - Drag-to-switch across tabs with rubber-band panel offset (4dp)
/// - Velocity-based jelly squash & stretch on the active glass lens pill
/// - Chromatic aberration rim + inner shadow during press/drag + haptic feedback
class LiquidFloatingNavBar extends ConsumerStatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<LiquidNavItem> items;

  const LiquidFloatingNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
  });

  @override
  ConsumerState<LiquidFloatingNavBar> createState() =>
      _LiquidFloatingNavBarState();
}

class _LiquidFloatingNavBarState extends ConsumerState<LiquidFloatingNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _slideCtrl;
  late final AnimationController _pressCtrl;
  double _dragValue = 0.0;
  double _rubberBandOffset = 0.0;
  double _velocity = 0.0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _dragValue = widget.selectedIndex.toDouble();
    _slideCtrl = AnimationController.unbounded(vsync: this)
      ..value = _dragValue
      ..addListener(() {
        setState(() {
          _dragValue = _slideCtrl.value;
        });
      });
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant LiquidFloatingNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex && !_isDragging) {
      _animateToIndex(widget.selectedIndex);
    }
  }

  void _animateToIndex(int index) {
    _slideCtrl.animateTo(
      index.toDouble(),
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutBack,
    );
  }

  @override
  void dispose() {
    _slideCtrl.dispose();
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(glassSettingsProvider);
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = !settings.isLight;
    final count = widget.items.length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final totalWidth = constraints.maxWidth;
          final innerWidth = (totalWidth - 8.0).clamp(1.0, double.infinity);
          final tabWidth = innerWidth / count;

          final pressProgress = _pressCtrl.value;
          final panelScale = 1.0 + (10.0 / math.max(totalWidth, 1.0)) * pressProgress;
          final clampedVel = (_velocity / 1200.0).clamp(-0.18, 0.18);
          final pillScaleX = (1.0 + 0.16 * pressProgress) / (1.0 - clampedVel * 0.75);
          final pillScaleY = (1.0 + 0.10 * pressProgress) * (1.0 - clampedVel * 0.25);

          return GestureDetector(
            onHorizontalDragStart: (details) {
              _isDragging = true;
              _pressCtrl.forward();
              final idx = ((details.localPosition.dx - 4.0) / tabWidth)
                  .clamp(0.0, (count - 1).toDouble());
              _slideCtrl.value = idx;
              HapticFeedback.selectionClick();
            },
            onHorizontalDragUpdate: (details) {
              final nextVal = (_dragValue + details.delta.dx / tabWidth)
                  .clamp(0.0, (count - 1).toDouble());
              _slideCtrl.value = nextVal;
              setState(() {
                _velocity = details.primaryDelta != null
                    ? details.primaryDelta! * 45.0
                    : 0.0;
                final frac = ((_rubberBandOffset + details.delta.dx) / totalWidth)
                    .clamp(-1.0, 1.0);
                _rubberBandOffset = 4.0 * frac.sign * Curves.easeOut.transform(frac.abs());
              });
            },
            onHorizontalDragEnd: (_) {
              _isDragging = false;
              _pressCtrl.reverse();
              final target = _dragValue.round().clamp(0, count - 1);
              _animateToIndex(target);
              setState(() {
                _rubberBandOffset = 0.0;
                _velocity = 0.0;
              });
              if (target != widget.selectedIndex) {
                HapticFeedback.lightImpact();
                widget.onSelected(target);
              }
            },
            onHorizontalDragCancel: () {
              _isDragging = false;
              _pressCtrl.reverse();
              _animateToIndex(widget.selectedIndex);
              setState(() {
                _rubberBandOffset = 0.0;
                _velocity = 0.0;
              });
            },
            child: Transform.translate(
              offset: Offset(_rubberBandOffset, 0),
              child: Transform.scale(
                scale: panelScale,
                child: LiquidGlassSurface(
                  height: 64,
                  borderRadius: BorderRadius.circular(999),
                  style: LiquidGlassStyle.prominent,
                  extraLightDegrees: -45.0,
                  padding: const EdgeInsets.all(4),
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // Active Liquid Lens Pill Indicator (with chromatic dispersion + velocity stretch)
                      Positioned(
                        left: (_dragValue * tabWidth).clamp(0.0, innerWidth - tabWidth),
                        top: 0,
                        bottom: 0,
                        width: tabWidth,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.diagonal3Values(
                            pillScaleX,
                            pillScaleY,
                            1.0,
                          ),
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(999),
                            style: LiquidGlassStyle.prominent,
                            extraLightDegrees: 90.0,
                            innerShadowProgress: pressProgress,
                            enableChromaticBorder: true,
                            tintColor: isDark
                                ? Colors.white.withOpacity(0.12 + 0.06 * pressProgress)
                                : accent.withOpacity(0.15 + 0.05 * pressProgress),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),

                      // Tab Items Row
                      Row(
                        children: List.generate(count, (index) {
                          final item = widget.items[index];
                          final dist = (_dragValue - index).abs();
                          final activeFraction = (1.0 - dist).clamp(0.0, 1.0);
                          final color = Color.lerp(
                            isDark ? Colors.white70 : Colors.black54,
                            isDark ? Colors.white : accent,
                            activeFraction,
                          )!;

                          return Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                if (index != widget.selectedIndex) {
                                  HapticFeedback.lightImpact();
                                  widget.onSelected(index);
                                }
                                _animateToIndex(index);
                              },
                              child: AnimatedScale(
                                scale: 1.0 + 0.12 * activeFraction * pressProgress,
                                duration: const Duration(milliseconds: 140),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      activeFraction > 0.5
                                          ? item.activeIcon
                                          : item.icon,
                                      size: 22,
                                      color: activeFraction > 0.5
                                          ? (isDark ? accent : accent)
                                          : color,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.visible,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: activeFraction > 0.5
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: color,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
