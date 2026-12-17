import 'sensor_event.dart';
import 'vehicle_profile.dart';

enum RiskLevel { none, low, medium, high }

class RiskAssessment {
  final RiskLevel level;
  final List<String> evidence;
  final List<String> missingDataWarnings;
  const RiskAssessment(this.level, this.evidence, this.missingDataWarnings);
}

/// Transparent, configurable rules. Wearable context alone NEVER
/// raises risk; it only supports visual/motion evidence.
class RiskEngine {
  final VehicleProfile profile;
  const RiskEngine(this.profile);

  RiskAssessment assess(List<SensorEvent> events) {
    final evidence = <String>[];
    final warnings = <String>[];
    var score = 0;
    var hasVisual = false;
    for (final e in events) {
      if (!e.isUsable) {
        warnings.add('${e.type}: ${e.quality.name}');
        continue;
      }
      if (e.type == 'eye_closure' &&
          (e.value ?? 0) >= profile.eyeClosureAlertSeconds &&
          e.confidence >= 0.6) {
        score += 3; hasVisual = true;
        evidence.add('Prolonged eye closure ${e.value}s '
            '(confidence ${e.confidence})');
      }
      if (e.type == 'yawn' && e.confidence >= 0.6) {
        score += 1; hasVisual = true;
        evidence.add('Yawning detected');
      }
      if (e.type == 'head_pose_down' && e.confidence >= 0.6) {
        score += 2; hasVisual = true;
        evidence.add('Head pose down / distraction indicator');
      }
    }
    final wearable = events.where((e) =>
        e.source == SensorSource.wearable && e.isUsable).toList();
    if (hasVisual && wearable.isNotEmpty) {
      evidence.add('Wearable context present (supporting only)');
    }
    if (!profile.faceVisibleExpected) {
      warnings.add('Face may not be visible for ${profile.name}');
    }
    final level = score >= 4 ? RiskLevel.high
        : score >= 2 ? RiskLevel.medium
        : score >= 1 ? RiskLevel.low : RiskLevel.none;
    return RiskAssessment(level, evidence, warnings);
  }
}
