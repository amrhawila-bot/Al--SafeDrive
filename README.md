# SafeDrive AI

Zero-budget-first, privacy-first, **advisory-only** vehicle safety prototype.
It never controls steering, braking, throttle, or any vehicle control.

## Phase 1 (this commit)
- Docs: roadmap, architecture, risks, privacy, setup
- Flutter skeleton: onboarding/consent, navigation, trip screen,
  camera preview with graceful fallback, sensor-status screen, reports
- Explainable rule-based risk engine (pure Dart, unit-testable)
- Vehicle profiles: car (MVP), motorcycle, bus/minibus, truck (architectural)
- SQLite local-first schema + normalized sensor event model
- Unit/widget tests (require Flutter SDK to run)

## Run
```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter run
```
Flutter SDK is required; it was not present on the build machine, so
analyze/test/device run are **NOT VERIFIED** yet. See docs/SETUP.md.

## Platforms
Android (Health Connect), iOS (HealthKit), and Windows desktop
(camera-first; wearable health data unavailable there by design,
never fabricated). See apps/mobile/windows/README.md.

## Principles
Camera works without a watch. Wearable data is context only, never a
medical diagnosis and never a sole safety trigger. No video upload by
default. Missing/stale/denied sensor data is shown explicitly.

Published GitHub skills/repos research and license rules:
docs/SKILLS_RESEARCH.md. Declared architecture: AGENTS.md.

## Radar alerts and background operation
Speed-camera alerts use OpenStreetMap `highway=speed_camera` /
`enforcement=maxspeed` nodes via the Overpass API, cached on device
for offline use. Data © OpenStreetMap contributors, licensed ODbL;
coverage is community-maintained and may be incomplete or outdated.
The first warning fires at **1.5 km**, repeating at **1 km, 500 m,
and 300 m**, with distance shown in Arabic, sound, and vibration.

During a trip on Android, a foreground service with a visible
notification follows location and repeats radar alerts in the
background as far as Android allows. Face/eye camera monitoring is
only guaranteed while the app is open and the screen is on: Android
restricts background camera access and Flutter's camera stream is
tied to the visible activity. Keep the phone mounted facing you.
