import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/drowsiness_monitor.dart';

void main() {
  final t0 = DateTime(2026, 1, 1);
  test('blink does not alert, sustained closure does', () {
    final m = DrowsinessMonitor();
    expect(m.add(now: t0, faceFound: true, eyeOpen: .1),
        MonitorAlert.none);
    expect(m.add(now: t0.add(const Duration(milliseconds: 300)),
        faceFound: true, eyeOpen: .9), MonitorAlert.none);
    m.add(now: t0.add(const Duration(seconds: 1)),
        faceFound: true, eyeOpen: .1);
    expect(m.add(now: t0.add(const Duration(milliseconds: 2300)),
        faceFound: true, eyeOpen: .05), MonitorAlert.eyesClosed);
  });
  test('no face and head down alert after sustained time', () {
    final m = DrowsinessMonitor();
    m.add(now: t0, faceFound: false);
    expect(m.add(now: t0.add(const Duration(seconds: 3)),
        faceFound: false), MonitorAlert.noFace);
    final m2 = DrowsinessMonitor();
    m2.add(now: t0, faceFound: true, eyeOpen: .9, headX: -30);
    expect(m2.add(now: t0.add(const Duration(seconds: 2)),
        faceFound: true, eyeOpen: .9, headX: -30),
        MonitorAlert.headDown);
  });
}
