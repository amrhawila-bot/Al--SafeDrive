# Published GitHub Skills & Repos Research — SafeDrive AI

Date: 2026-12-17. Method: web search of published agent skills
(SKILL.md) and reference repositories. Principles were extracted and
adapted; **no code was copied** from any repository below. Licenses
are recorded so future phases can reuse code legally with attribution
where a license permits it.

Honest headline: there is **no single specialized published skill**
for "Flutter + MediaPipe driver monitoring + Health Connect/HealthKit".
The usable material is: official Flutter/Dart agent skills, community
Flutter skills, official platform samples, and MIT/Apache reference
implementations for drowsiness detection.

## 1. Flutter architecture & testing (agent skills)

| Source | License | What it teaches |
|---|---|---|
| [flutter/agent-plugins](https://github.com/flutter/agent-plugins) (official Flutter team) | see repo | Skills: `flutter-apply-architecture-best-practices` (layered UI/Logic/Data), `flutter-add-widget-test`, `flutter-add-integration-test`, declarative routing, JSON serialization |
| dart-lang/skills (official Dart team, referenced by Flutter docs) | see repo | Unit-test authoring with `package:test`, static-analysis remediation (`dart analyze`/`dart fix`), dependency resolution |
| abdelrahman-abied/flutter-pro-skills (community) | see repo | Architecture judged by the app's own declared pattern; `flutter-testing` strategy: test pyramid — many fast pure-Dart unit tests, fewer widget tests (one per view state), few integration tests; declare architecture in `AGENTS.md` |
| madteacher/mad-agents-skills `flutter-architecture` (community) | see repo | Inspect `pubspec.yaml`/`lib/` first, smallest architecture that fits, validate with `flutter analyze` + focused `flutter test`, state missing verification honestly |
| zakariaf/Flutter-Skills `flutter-architecture` (community) | see repo | Feature-first layered MVVM, downward-only dependency DAG, repositories as single source of truth — heavier than Phase 1 needs |

Applied now:
- `AGENTS.md` added declaring SafeDrive's architecture (layered:
  pure-Dart `domain/` with no Flutter imports, `data/`, `screens/`),
  so future agents/tools judge code by it (flutter-pro-skills idea).
- Test pyramid kept: domain logic (risk engine, eye state) gets pure
  unit tests first; one widget test; integration tests deferred until
  a device run exists.
- Deferred: Riverpod/Bloc state management, go_router, feature-first
  restructure — Phase 1 is intentionally small (madteacher principle:
  smallest architecture that fits). Revisit when screens multiply.

## 2. MediaPipe face / eye monitoring

| Source | License | Applicable principle |
|---|---|---|
| google-ai-edge/mediapipe (official) | Apache-2.0 (code + Face Landmarker model cards) | Face Landmarker Tasks API: 478 landmarks, blendshapes, on-device, input not sent to Google servers. Commercial use allowed under Apache-2.0 with notices |
| imprvhub/somnolence-detection | MIT | Eye Aspect Ratio (EAR) from 6 eye landmarks; prolonged closure, not single frames |
| murugavel03/AI-Driver-Drowsiness-Distraction-Monitor | MIT | EAR + Mouth Aspect Ratio (MAR) + head pose (PnP), multi-level alerts; example threshold EAR < 0.25 sustained ~0.5 s — a starting point to calibrate, not a validated value |
| esraaH2/DrowSim-FYP | MIT | Hysteresis counter (+1 closed / −2 open) to stop blink-triggered false alarms; pose-invariant "TrueEAR"; hybrid rules + ML only later |
| ATemova/face-mesh | MIT | Current Tasks API (legacy `mp.solutions.face_mesh` removed in newer MediaPipe), PERCLOS + microsleep + yawn, 1-Euro smoothing of head pose |

Applied now:
- `lib/domain/eye_state.dart`: pure-Dart EAR computation from 6
  landmark points, hysteresis counter, and PERCLOS over a sliding
  window — original implementation of the published principles,
  unit-tested, no camera/MediaPipe dependency yet.
- Deferred to Phase 3: actual MediaPipe Face Landmarker integration
  (Tasks API + `face_landmarker.task` bundle, Apache-2.0 notices),
  threshold calibration per user/lighting/glasses, head-pose PnP,
  false-alarm-per-hour measurement. Thresholds in code are labeled
  uncalibrated defaults.

## 3. Android Health Connect

| Source | License | Applicable principle |
|---|---|---|
| android/health-samples (official Android) | Apache-2.0 (Android samples) | `HealthConnectSample`: MVVM, permission management, CRUD + aggregation + differential change tracking with `androidx.health.connect`; Health Connect preferred over legacy Health Platform/Google Fit |
| vitoksmile/HealthKMP | Apache-2.0 | One wrapper over HealthKit + Health Connect; device must actually have Health Connect installed — availability must be checked, never assumed |
| dev-eyoungmin/healthspec | MIT | Typed cross-platform health-type mapping; behavior a client must implement: permissions, availability, incremental sync, aggregation, de-duplication |
| tiwut/HC-Dash | MIT | Privacy-first offline dashboard: Health Connect → local Room/SQLite only |
| GuyOnWifi/heartwood | GPL-3.0 | Read-only, nothing leaves device — principle only; **GPL code must not be copied** into this project |

Applied now: Phase 1 already stores normalized events locally with
source/timestamp/quality and shows unavailable states honestly.
Deferred to Phase 2: Kotlin bridge following the official sample's
permission flow (check availability → request only needed read
permissions → handle denial), incremental reads, de-duplication by
record id + source app.

## 4. iOS HealthKit

| Source | License | Applicable principle |
|---|---|---|
| dev-eyoungmin/healthspec | MIT | Same typed mapping on Swift side; availability + authorization behavior |
| PulsHealth/pulshealth | Apache-2.0 | Read-only HealthKit access, user-controlled export, self-hosted optional sync |
| soma-intelligence/karla-health | AGPL-3.0 | On-device scoring, no account — principle only; **AGPL code must not be copied** |
| mkhoshpour/healthkit-sample-generator | MIT | Generating sample HealthKit data for simulator testing (clearly synthetic) |

Deferred to Phase 4: Swift bridge with entitlements, authorization
request for read-only types, anchored queries for incremental sync,
simulator sample data clearly labeled demo. Samsung watch ↔ iPhone
compatibility is **not** assumed.

## 5. Privacy-first edge AI

| Source | License | Applicable principle |
|---|---|---|
| iamnippon/innerlight | MIT | ONNX Runtime Mobile fully offline; explicit "not a clinical tool" safety framing |
| gfddmw/Lightweight-SRT | see repo | Zero-cloud by design: extract landmarks/skeleton on-device, never upload camera video; INT8 quantization + XNNPACK for latency |
| XformAI/EDGEVDB | see repo | Honesty pattern: fallback must be labeled as fallback, never presented as the real model |

Applied now: no video upload, derived events only in SQLite, demo/
missing data labeled explicitly, advisory-only framing in README.
Deferred: ONNX Runtime evaluation only if a learned model is ever
justified by consented labeled data (Phase 5+); MediaPipe Tasks
already covers Phase 3 on-device.

## License rules for this project

- MIT / Apache-2.0 sources: code may be reused later **with**
  copyright + license notices preserved and attribution in
  `docs/SKILLS_RESEARCH.md` / NOTICE.
- GPL-3.0 / AGPL-3.0 sources (heartwood, karla-health, health
  webhook/watch projects): principles only, never copy code.
- MediaPipe model bundle: Apache-2.0 per model cards; keep notices
  when bundling `face_landmarker.task` in Phase 3.

## 6. Camera ML Kit, Health Connect sources, foreground service, OSM radar (2026-12-18)

Checked again for the camera/watch/radar round. Honest headline:
still **no single specialized published skill** covering SafeDrive's
combination. Relevant published skills found and used as principles
only (no code copied):

| Source | License | Principle applied |
|---|---|---|
| iChintanSoni/skills-master `foreground-services` SKILL.md | MIT | Declare `foregroundServiceType="location"` + matching `FOREGROUND_SERVICE_LOCATION` permission, post the required notification and call `startForeground` promptly with the typed overload |
| iChintanSoni/skills-master `ml-kit` SKILL.md | MIT (repo) | On-device ML Kit face detection for latency/privacy/offline; enabling contours+landmarks+classification together multiplies latency, so enable only what the feature needs |
| vennamprasad/Awesome-Android-AI-Agent-Skills | see repo | Catalog only: `android-camerax-mlkit`, `android-background-execution`, `android-notifications` skills exist; no code taken |
| shinyorg/skills (`shiny-health`, `shiny-locations`) | see repo | HealthKit/Health Connect + GPS/geofencing guidance is for .NET MAUI/Shiny, not Flutter — principle only, not applicable code |
| solutionforest android-health-connect `skills.md` | see site | React Native library skill; useful honesty pattern (Health Connect has no push, first read may be empty while Samsung Health syncs) — applied as UI copy, no code |
| OpenStreetMap / Overpass API | ODbL (data) | `highway=speed_camera` / `enforcement=maxspeed` nodes, attribution "© OpenStreetMap contributors", cache locally, warn coverage may be incomplete |

Applied in this round:
- Foreground service typed `location` with matching permission,
  visible notification, typed `startForeground` on API 29+.
- ML Kit: classification + contours only (landmarks dropped to
  reduce latency), eye-open estimate combines probability with
  eye-contour aspect ratio, live Arabic diagnostic.
- Health Connect: actual record `metadata.device` (manufacturer /
  model / type) and `dataOrigin` are shown; a watch is only claimed
  when the record itself says so.
- Radar: Overpass query with a descriptive User-Agent, on-device
  cache for offline alerts, ODbL attribution in UI and README,
  first alert at 1.5 km repeating at 1 km / 500 m / 300 m.
