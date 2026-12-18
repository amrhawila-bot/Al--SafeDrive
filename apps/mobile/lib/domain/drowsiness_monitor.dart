/// Pure-Dart drowsiness logic fed by on-device face detection.
/// Thresholds are UNCALIBRATED defaults; tune with measured
/// false-alarms/hour per user/lighting/glasses before claims.
enum MonitorAlert { none, eyesClosed, headDown, headTurned, noFace }

class DrowsinessMonitor {
  final double closedThreshold;
  final Duration closedFor;
  final Duration headFor;
  final Duration noFaceFor;
  DateTime? _closedSince, _headSince, _noFaceSince;
  DrowsinessMonitor({
    this.closedThreshold = 0.35,
    this.closedFor = const Duration(milliseconds: 1200),
    this.headFor = const Duration(seconds: 2),
    this.noFaceFor = const Duration(seconds: 3),
  });

  /// [eyeOpen] average open probability 0..1, null = unknown.
  /// [headX]/[headY] Euler degrees, null = unknown.
  MonitorAlert add({
    required DateTime now,
    required bool faceFound,
    double? eyeOpen,
    double? headX,
    double? headY,
  }) {
    if (!faceFound) {
      _closedSince = _headSince = null;
      _noFaceSince ??= now;
      return now.difference(_noFaceSince!) >= noFaceFor
          ? MonitorAlert.noFace : MonitorAlert.none;
    }
    _noFaceSince = null;
    if (eyeOpen != null && eyeOpen < closedThreshold) {
      _closedSince ??= now;
      if (now.difference(_closedSince!) >= closedFor) {
        return MonitorAlert.eyesClosed;
      }
    } else if (eyeOpen != null) {
      _closedSince = null;
    }
    final headBad = (headX != null && headX < -22) ||
        (headY != null && headY.abs() > 38);
    if (headBad) {
      _headSince ??= now;
      if (now.difference(_headSince!) >= headFor) {
        return (headX != null && headX < -22)
            ? MonitorAlert.headDown : MonitorAlert.headTurned;
      }
    } else {
      _headSince = null;
    }
    return MonitorAlert.none;
  }
}
