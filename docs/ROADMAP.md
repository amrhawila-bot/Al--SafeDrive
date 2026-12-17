# Roadmap
Phase 1: docs + Flutter skeleton + risk rules + profiles + local schema + tests.
Phase 2: Android Health Connect bridge (Kotlin) with runtime permissions.
Phase 3: camera driver monitoring (MediaPipe/OpenCV evaluation, on-device).
Phase 4: iOS HealthKit bridge (Swift) + entitlements.
Phase 5: near-miss event logging from real motion signals only.
Phase 6: optional backend/dashboard with explicit consent.
Later: ML only after consented, labeled data + held-out test set.
MVP priority: passenger car, smartphone camera, optional Samsung watch.

Phase 2/4 status (2026-12-17): Kotlin Health Connect manager +
Swift HealthKit manager + Dart platform-channel bridge + sensor
status UI wiring + denied/stale/missing tests written. Platform
folders, manifest/entitlement wiring, and device runs still pending
Flutter SDK (Android) and Mac/Xcode (iOS): NOT RUN.

Windows desktop (2026-12-17): platform guards added
(domain/platform_support.dart + data/platform_info.dart) — health
bridge honestly unavailable on desktop, camera-first via webcam,
responsive wide-window layout, windows/README.md with setup/build.
Windows folder generation + build/run: NOT RUN (needs Flutter SDK
+ Visual Studio on a Windows PC).
