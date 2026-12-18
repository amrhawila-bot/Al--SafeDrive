import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/drowsiness_monitor.dart';

void main() {
  final t0 = DateTime(2026, 1, 1);
  test('blink does not alert, sustained closure does', () {
    final m = DrowsinessMonitor();
    expect(m.add(now: t0, faceFound: true, eyeOpen: .1), MonitorAlert.none);
    expect(
        m.add(
            now: t0.add(const Duration(milliseconds: 300)),
            faceFound: true,
            eyeOpen: .9),
        MonitorAlert.none);
    m.add(
        now: t0.add(const Duration(seconds: 1)), faceFound: true, eyeOpen: .1);
    expect(
        m.add(
            now: t0.add(const Duration(milliseconds: 2300)),
            faceFound: true,
            eyeOpen: .05),
        MonitorAlert.eyesClosed);
  });
  test('no face and head down alert after sustained time', () {
    final m = DrowsinessMonitor();
    m.add(now: t0, faceFound: false);
    expect(m.add(now: t0.add(const Duration(seconds: 3)), faceFound: false),
        MonitorAlert.noFace);
    final m2 = DrowsinessMonitor();
    m2.add(now: t0, faceFound: true, eyeOpen: .9, headX: -30);
    expect(
        m2.add(
            now: t0.add(const Duration(seconds: 2)),
            faceFound: true,
            eyeOpen: .9,
            headX: -30),
        MonitorAlert.headDown);
  });

  test('eye estimate uses contour when probability missing/optimistic', () {
    expect(
        eyeOpenEstimate(probability: null, contourRatio: 0.05), lessThan(0.1));
    expect(
        eyeOpenEstimate(probability: 0.9, contourRatio: 0.05), lessThan(0.1));
    expect(eyeOpenEstimate(probability: 0.9, contourRatio: 0.30),
        closeTo(0.9, 0.001));
    expect(eyeOpenEstimate(), isNull);
  });

  test('eyes closed 2 seconds alerts, with frame flicker tolerated', () {
    final m = DrowsinessMonitor();
    final t0 = DateTime(2026, 12, 18, 23);
    MonitorAlert at(int ms, double eye) => m.add(
        now: t0.add(Duration(milliseconds: ms)),
        faceFound: true,
        eyeOpen: eye);
    expect(at(0, 0.1), MonitorAlert.none);
    expect(at(500, 0.1), MonitorAlert.none);
    // One optimistic flicker frame must not restart the timer.
    expect(at(700, 0.9), MonitorAlert.none);
    expect(at(900, 0.1), MonitorAlert.none);
    // Alert fires at 1s of closure, well within the 2s promise.
    expect(at(1000, 0.1), MonitorAlert.eyesClosed);
    expect(at(2000, 0.1), MonitorAlert.eyesClosed);
    expect(m.closedProgress, 1);
  });

  test('normal blink and sustained open eye never alert', () {
    final m = DrowsinessMonitor();
    final t0 = DateTime(2026, 12, 18, 23);
    MonitorAlert at(int ms, double eye) => m.add(
        now: t0.add(Duration(milliseconds: ms)),
        faceFound: true,
        eyeOpen: eye);
    expect(at(0, 0.1), MonitorAlert.none); // blink starts
    expect(at(250, 0.95), MonitorAlert.none);
    expect(at(800, 0.95), MonitorAlert.none); // sustained open clears
    expect(at(900, 0.1), MonitorAlert.none); // new closure restarts
    expect(at(1500, 0.1), MonitorAlert.none);
    expect(at(1900, 0.1), MonitorAlert.eyesClosed);
  });
}
