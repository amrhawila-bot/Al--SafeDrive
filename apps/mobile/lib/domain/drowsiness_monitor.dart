/// Pure-Dart drowsiness logic fed by on-device face detection.
/// Thresholds are UNCALIBRATED defaults; tune with measured
/// false-alarms/hour per user/lighting/glasses before claims.
enum MonitorAlert { none, eyesClosed, headDown, headTurned, noFace }

/// Combines ML Kit classification probability with an eye-contour
/// aspect ratio (height / width). Some devices return no eye-open
/// probability, and a clearly flattened contour is strong evidence
/// of closure even when the probability is optimistic. Returns a
/// 0..1 open estimate, or null when neither signal exists.
double? eyeOpenEstimate({double? probability, double? contourRatio}) {
  double? contourEstimate;
  if (contourRatio != null && contourRatio.isFinite) {
    // Typical open-eye contour ratio is roughly 0.22–0.35; a closed
    // eye flattens toward 0.03–0.10. Map conservatively.
    contourEstimate = ((contourRatio - 0.04) / 0.20).clamp(0.0, 1.0);
  }
  if (probability == null) return contourEstimate;
  if (contourEstimate == null) return probability.clamp(0.0, 1.0);
  return probability < contourEstimate
      ? probability.clamp(0.0, 1.0)
      : contourEstimate;
}

class DrowsinessMonitor {
  final double closedThreshold;
  final Duration closedFor;
  final Duration headFor;
  final Duration noFaceFor;
  DateTime? _closedSince, _headSince, _noFaceSince, _openSince;
  DateTime? _lastNow;

  /// 0..1 progress toward the eyes-closed alert (for live UI).
  double get closedProgress {
    if (_closedSince == null || _lastNow == null) return 0;
    return (_lastNow!.difference(_closedSince!).inMilliseconds /
            closedFor.inMilliseconds)
        .clamp(0.0, 1.0);
  }
  DrowsinessMonitor({
    this.closedThreshold = 0.45,
    this.closedFor = const Duration(milliseconds: 1000),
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
    _lastNow = now;
    if (!faceFound) {
      _closedSince = _headSince = null;
      _noFaceSince ??= now;
      return now.difference(_noFaceSince!) >= noFaceFor
          ? MonitorAlert.noFace
          : MonitorAlert.none;
    }
    _noFaceSince = null;
    if (eyeOpen != null && eyeOpen < closedThreshold) {
      _openSince = null;
      _closedSince ??= now;
      if (now.difference(_closedSince!) >= closedFor) {
        return MonitorAlert.eyesClosed;
      }
    } else if (eyeOpen != null) {
      // Flicker tolerance: one optimistic frame must not restart
      // the closure timer. Only a sustained open eye (>=400 ms)
      // clears it, so a real 2-second closure always alerts.
      _openSince ??= now;
      if (now.difference(_openSince!) >=
          const Duration(milliseconds: 400)) {
        _closedSince = null;
      }
    }
    final headBad =
        (headX != null && headX < -22) || (headY != null && headY.abs() > 38);
    if (headBad) {
      _headSince ??= now;
      if (now.difference(_headSince!) >= headFor) {
        return (headX != null && headX < -22)
            ? MonitorAlert.headDown
            : MonitorAlert.headTurned;
      }
    } else {
      _headSince = null;
    }
    return MonitorAlert.none;
  }
}
