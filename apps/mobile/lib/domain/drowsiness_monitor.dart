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
  // Alerting uses ML Kit eye-open probability ONLY. The contour
  // ratio proved unreliable on device (glasses/lighting flattened
  // it while the eyes were open, causing false buzzing), so it is
  // accepted for API compatibility but never drives an alert.
  // Unknown probability = unknown eye state = no alert.
  if (probability == null || !probability.isFinite) return null;
  return probability.clamp(0.0, 1.0);
}

class DrowsinessMonitor {
  final double closedThreshold;
  final Duration closedFor;
  final Duration headFor;
  final Duration noFaceFor;
  DateTime? _closedSince, _headDownSince, _headTurnedSince, _noFaceSince, _openSince;
  int _closedSamples = 0, _openSamples = 0;
  // Per-driver calibration: the first seconds of a visible face
  // establish this driver's open-eye baseline (glasses/lighting
  // can make "open" read 0.5 instead of 0.95). The closed
  // threshold adapts below that baseline.
  final List<double> _calibration = [];
  double? _baseline;
  double? _smoothedEye;
  bool get isCalibrating => _baseline == null;
  double get effectiveClosedThreshold {
    final b = _baseline;
    if (b == null) return closedThreshold;
    // Lighting/glare can drag an OPEN eye from 0.96 toward 0.35;
    // a truly closed eye reads near zero. Cap at 0.30 so a
    // lighting dip alone cannot fake sleep.
    final adapted = (b * 0.45).clamp(0.12, 0.30);
    return adapted < closedThreshold ? adapted : closedThreshold;
  }
  DateTime? _lastNow;
  double? get baseline => _baseline;

  /// Re-run open-eye calibration after a lighting change. No eye
  /// alert fires while calibrating.
  void resetCalibration() {
    _calibration.clear();
    _baseline = null;
    _smoothedEye = null;
    _closedSince = _openSince = null;
    _closedSamples = _openSamples = 0;
  }

  /// 0..1 progress toward the eyes-closed alert (for live UI).
  double get closedProgress {
    if (_closedSince == null || _lastNow == null) return 0;
    return (_lastNow!.difference(_closedSince!).inMilliseconds /
            closedFor.inMilliseconds)
        .clamp(0.0, 1.0);
  }
  DrowsinessMonitor({
    this.closedThreshold = 0.30,
    this.closedFor = const Duration(milliseconds: 1600),
    this.headFor = const Duration(seconds: 3),
    this.noFaceFor = const Duration(seconds: 5),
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
      _closedSince = _headDownSince = _headTurnedSince = null;
      _closedSamples = _openSamples = 0;
      _noFaceSince ??= now;
      return now.difference(_noFaceSince!) >= noFaceFor
          ? MonitorAlert.noFace
          : MonitorAlert.none;
    }
    _noFaceSince = null;
    if (eyeOpen == null) {
      // Unknown eye state must never alert and must not keep a
      // stale closure timer alive.
      _closedSince = null;
      _closedSamples = _openSamples = 0;
      _smoothedEye = null;
    } else {
      // Smooth single-frame spikes (EMA) before deciding.
      _smoothedEye = _smoothedEye == null
          ? eyeOpen
          : _smoothedEye! * 0.6 + eyeOpen * 0.4;
      if (_baseline == null) {
        _calibration.add(eyeOpen);
        if (_calibration.length >= 24) {
          final sorted = [..._calibration]..sort();
          // Median of the calibration window = open-eye baseline.
          // If it is implausibly low (eyes were closed / bad
          // light), fall back to a conservative default.
          final median = sorted[sorted.length ~/ 2];
          _baseline = median >= 0.35 ? median : 0.55;
        }
        // No eye alert while calibrating.
        return MonitorAlert.none;
      }
    }
    final eye = _smoothedEye;
    if (eye != null && eye < effectiveClosedThreshold) {
      _openSince = null;
      _closedSince ??= now;
      _closedSamples++;
      // Require sustained closure AND a majority of closed frames:
      // a few noisy frames among open ones must not alert, while a
      // real ~2s closure (mostly closed frames) always does.
      final total = _closedSamples + _openSamples;
      final mostlyClosed = total == 0 || _closedSamples / total >= 0.65;
      if (now.difference(_closedSince!) >= closedFor &&
          _closedSamples >= 3 &&
          mostlyClosed) {
        return MonitorAlert.eyesClosed;
      }
    } else if (eye != null) {
      if (_closedSince != null) _openSamples++;
      // Flicker tolerance: one optimistic frame must not restart
      // the closure timer. Only a sustained open eye (>=350 ms)
      // clears it.
      _openSince ??= now;
      if (now.difference(_openSince!) >=
          const Duration(milliseconds: 350)) {
        _closedSince = null;
        _closedSamples = _openSamples = 0;
      }
    }
    // Stricter head thresholds: glancing at mirrors/dashboard is
    // normal driving and must not alert. Only a clearly dropped
    // head for 3s, or a far turn held for 4s, counts.
    if (headX != null && headX < -28) {
      _headDownSince ??= now;
      if (now.difference(_headDownSince!) >= headFor) {
        return MonitorAlert.headDown;
      }
    } else {
      _headDownSince = null;
    }
    if (headY != null && headY.abs() > 50) {
      _headTurnedSince ??= now;
      if (now.difference(_headTurnedSince!) >=
          const Duration(seconds: 4)) {
        return MonitorAlert.headTurned;
      }
    } else {
      _headTurnedSince = null;
    }
    return MonitorAlert.none;
  }
}
