import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../theme/app_theme.dart';

/// Mirrors KernelSU FloatingBottomBar.kt rememberQuantizedGravityAngle().
/// Quantizes gravity angle in 3-degree steps so specular glass highlights
/// rotate smoothly with device tilt without jitter.
class TiltLightNotifier extends StateNotifier<double> {
  StreamSubscription<AccelerometerEvent>? _sub;
  static const double _stepRad = 3.0 * math.pi / 180.0;
  static const double _thresholdSq = 0.01;

  TiltLightNotifier(bool enabled) : super(-math.pi / 2) {
    if (enabled) {
      _startListening();
    }
  }

  void _startListening() {
    try {
      _sub = accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 80),
      ).listen(
        (event) {
          final gx = event.x / 9.81;
          final gy = event.y / 9.81;
          final magSq = gx * gx + gy * gy;
          if (magSq > _thresholdSq) {
            final angle =
                (math.atan2(gy, gx) / _stepRad).roundToDouble() * _stepRad;
            if ((angle - state).abs() >= _stepRad * 0.9) {
              state = angle;
            }
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // Fallback gracefully on emulators without accelerometer
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final tiltLightAngleProvider =
    StateNotifierProvider<TiltLightNotifier, double>((ref) {
  final enabled = ref.watch(
    glassSettingsProvider.select((s) => s.enableTiltHighlight && s.enableLiquidGlass),
  );
  return TiltLightNotifier(enabled);
});
