import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/eye_state.dart';

void main() {
  group('eyeAspectRatio', () {
    test('open eye has higher EAR than closed eye', () {
      final open = eyeAspectRatio(const [
        Landmark(0, 0), Landmark(1, -1), Landmark(2, -1),
        Landmark(3, 0), Landmark(2, 1), Landmark(1, 1),
      ])!;
      final closed = eyeAspectRatio(const [
        Landmark(0, 0), Landmark(1, -0.1), Landmark(2, -0.1),
        Landmark(3, 0), Landmark(2, 0.1), Landmark(1, 0.1),
      ])!;
      expect(open, greaterThan(closed));
    });

    test('degenerate input returns null, never fabricated', () {
      expect(eyeAspectRatio(const [Landmark(0, 0)]), isNull);
    });
  });

  group('EyeClosureTracker hysteresis', () {
    test('normal blinks do not trigger alert', () {
      final t = EyeClosureTracker(alertCounter: 15);
      var alert = false;
      for (var i = 0; i < 50; i++) {
        alert = t.addFrame(0.10); // closed 1 frame
        alert = t.addFrame(0.35); // open
        alert = t.addFrame(0.35); // open
      }
      expect(alert, isFalse);
    });

    test('sustained closure triggers alert', () {
      final t = EyeClosureTracker(alertCounter: 15);
      var alert = false;
      for (var i = 0; i < 15; i++) {
        alert = t.addFrame(0.10);
      }
      expect(alert, isTrue);
    });

    test('missing frames neither raise nor clear, PERCLOS honest', () {
      final t = EyeClosureTracker();
      expect(t.perclos, isNull);
      t.addFrame(null);
      expect(t.perclos, isNull);
      t.addFrame(0.10);
      t.addFrame(0.35);
      expect(t.perclos, 0.5);
    });
  });
}
