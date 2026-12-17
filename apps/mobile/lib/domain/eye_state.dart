import 'dart:math' as math;

/// Pure-Dart eye-state math for Phase 3 camera monitoring.
/// Principles adapted from published MediaPipe drowsiness repos
/// (see docs/SKILLS_RESEARCH.md); original implementation, no
/// copied code. Thresholds are UNCALIBRATED defaults — they must
/// be tuned per user, lighting, glasses, and camera angle with
/// measured false-alarms/hour before any safety claim.

class Landmark {
  final double x;
  final double y;
  const Landmark(this.x, this.y);
}

double _dist(Landmark a, Landmark b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}

/// Eye Aspect Ratio from 6 eye landmarks ordered
/// [corner, upper1, upper2, corner2, lower2, lower1].
/// Lower EAR = more closed. Returns null on degenerate input
/// instead of fabricating a value.
double? eyeAspectRatio(List<Landmark> eye) {
  if (eye.length != 6) return null;
  final horizontal = _dist(eye[0], eye[3]);
  if (horizontal <= 0) return null;
  final vertical = _dist(eye[1], eye[5]) + _dist(eye[2], eye[4]);
  return vertical / (2 * horizontal);
}

/// Hysteresis counter: +1 per closed frame, -2 per open frame,
/// so normal blinks do not accumulate into a false alarm.
class EyeClosureTracker {
  final double earThreshold; // uncalibrated default 0.25
  final int alertCounter; // frames of net closure to alert
  int _counter = 0;
  final List<bool> _window = [];
  final int windowSize;

  EyeClosureTracker({
    this.earThreshold = 0.25,
    this.alertCounter = 15,
    this.windowSize = 300,
  });

  /// Feed one frame's EAR (null = face/eye not detected).
  /// Returns true when sustained closure is indicated.
  /// Missing frames neither raise nor clear the counter;
  /// they are excluded from PERCLOS.
  bool addFrame(double? ear) {
    if (ear == null) return _counter >= alertCounter;
    final closed = ear < earThreshold;
    _counter = closed ? _counter + 1 : math.max(0, _counter - 2);
    _window.add(closed);
    if (_window.length > windowSize) _window.removeAt(0);
    return _counter >= alertCounter;
  }

  /// PERCLOS: fraction of detected frames with eyes closed
  /// over the sliding window. Null when no frames detected.
  double? get perclos {
    if (_window.isEmpty) return null;
    return _window.where((c) => c).length / _window.length;
  }

  int get counter => _counter;
}
