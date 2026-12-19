import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/drowsiness_monitor.dart';

void main() {
  final t0 = DateTime(2026, 12, 19, 7);

  /// Feeds [count] frames at 8 fps starting at [startMs].
  MonitorAlert feed(DrowsinessMonitor m, int startMs, int count, double? eye,
      {double? headX, double? headY}) {
    var alert = MonitorAlert.none;
    for (var i = 0; i < count; i++) {
      alert = m.add(
        now: t0.add(Duration(milliseconds: startMs + i * 125)),
        faceFound: true,
        eyeOpen: eye,
        headX: headX,
        headY: headY,
      );
    }
    return alert;
  }

  test('eyes OPEN never alert, even with a low open baseline (glasses)',
      () {
    final m = DrowsinessMonitor();
    // Calibration with open eyes reading only 0.55.
    expect(feed(m, 0, 24, 0.55), MonitorAlert.none);
    expect(m.isCalibrating, isFalse);
    // Sustained open eyes at the same reading: no alert, ever.
    expect(feed(m, 3000, 80, 0.55), MonitorAlert.none);
    expect(feed(m, 14000, 80, 0.7), MonitorAlert.none);
  });

  test('lighting dip with eyes open does not fake sleep', () {
    final m = DrowsinessMonitor();
    feed(m, 0, 24, 0.96); // bright-light open baseline
    // Glare/shadow drags the open-eye reading to 0.35 and holds it.
    expect(feed(m, 3000, 80, 0.35), MonitorAlert.none);
    expect(m.effectiveClosedThreshold, lessThanOrEqualTo(0.30));
  });

  test('recalibration after lighting change suppresses eye alert', () {
    final m = DrowsinessMonitor();
    feed(m, 0, 24, 0.96);
    m.resetCalibration();
    expect(m.isCalibrating, isTrue);
    expect(feed(m, 3000, 24, 0.45), MonitorAlert.none);
    expect(m.isCalibrating, isFalse);
    expect(feed(m, 7000, 80, 0.45), MonitorAlert.none);
  });

  test('unknown eye state never alerts', () {
    final m = DrowsinessMonitor();
    feed(m, 0, 24, 0.9);
    expect(feed(m, 3000, 80, null), MonitorAlert.none);
  });

  test('noisy alternating frames do not alert', () {
    final m = DrowsinessMonitor();
    feed(m, 0, 24, 0.9);
    var alert = MonitorAlert.none;
    for (var i = 0; i < 64; i++) {
      alert = m.add(
        now: t0.add(Duration(milliseconds: 3000 + i * 125)),
        faceFound: true,
        eyeOpen: i.isEven ? 0.15 : 0.9,
      );
      expect(alert, isNot(MonitorAlert.eyesClosed));
    }
  });

  test('real sustained closure alerts within 2 seconds', () {
    final m = DrowsinessMonitor();
    feed(m, 0, 24, 0.9); // calibrate open
    // Close eyes: alert must fire by ~2s of closure.
    var alert = MonitorAlert.none;
    var alertAtMs = -1;
    for (var i = 0; i < 24; i++) {
      alert = m.add(
        now: t0.add(Duration(milliseconds: 3000 + i * 125)),
        faceFound: true,
        eyeOpen: 0.05,
      );
      if (alert == MonitorAlert.eyesClosed && alertAtMs < 0) {
        alertAtMs = i * 125;
      }
    }
    expect(alert, MonitorAlert.eyesClosed);
    expect(alertAtMs, greaterThanOrEqualTo(0));
    expect(alertAtMs, lessThanOrEqualTo(2000));
  });

  test('normal blink does not alert', () {
    final m = DrowsinessMonitor();
    feed(m, 0, 24, 0.9);
    expect(feed(m, 3000, 2, 0.05), MonitorAlert.none); // 250ms blink
    expect(feed(m, 3400, 40, 0.95), MonitorAlert.none);
  });

  test('mirror glance / dashboard look do not alert; held head-down does',
      () {
    final m = DrowsinessMonitor();
    feed(m, 0, 24, 0.9);
    // Turned 45 degrees for 2s (mirror/shoulder check): no alert.
    expect(feed(m, 3000, 16, 0.9, headY: 45), MonitorAlert.none);
    // Head down -24 for 3s (dashboard): no alert.
    expect(feed(m, 6000, 24, 0.9, headX: -24), MonitorAlert.none);
    // Clearly dropped head held 3s+: alert.
    expect(feed(m, 10000, 32, 0.9, headX: -35), MonitorAlert.headDown);
  });

  test('no face alerts only after 5 seconds', () {
    final m = DrowsinessMonitor();
    m.add(now: t0, faceFound: false);
    expect(m.add(now: t0.add(const Duration(seconds: 3)), faceFound: false),
        MonitorAlert.none);
    expect(m.add(now: t0.add(const Duration(seconds: 5)), faceFound: false),
        MonitorAlert.noFace);
  });

  test('eye estimate: probability only, contour never overrides', () {
    expect(eyeOpenEstimate(probability: 0.9, contourRatio: 0.03), 0.9);
    expect(eyeOpenEstimate(probability: null, contourRatio: 0.03), isNull);
    expect(eyeOpenEstimate(), isNull);
  });
}
