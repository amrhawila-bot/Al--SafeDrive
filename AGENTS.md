# SafeDrive AI — declared architecture

Advisory-only, privacy-first, zero-budget-first vehicle safety
prototype. Never controls steering, braking, throttle, or any
vehicle control.

## Architecture (judge code by this)
Layered, smallest structure that fits Phase 1:
- `apps/mobile/lib/domain/` — pure Dart, NO Flutter imports.
  Risk engine, vehicle profiles, sensor events, eye-state math.
  Unit-tested first (test pyramid: many domain tests, few widget
  tests, integration tests only with a real device run).
- `apps/mobile/lib/data/` — local-first SQLite persistence,
  derived events only, never raw video.
- `apps/mobile/lib/screens/` — Flutter UI; missing/stale/denied
  sensor data is shown explicitly, never fabricated.
- Native bridges later: Kotlin Health Connect (Phase 2),
  MediaPipe Face Landmarker Tasks API (Phase 3),
  Swift HealthKit (Phase 4). Check official docs before coding
  platform APIs; never invent API methods or permissions.

## Rules
- Wearable data is context only: never a medical diagnosis, never
  a sole safety trigger. Heart rate alone never raises risk.
- Camera must work without a watch. Motorcycle profile must not
  assume a visible face.
- No paid dependency silently; propose a free fallback or mark
  optional. No video upload by default.
- License hygiene: MIT/Apache-2.0 reuse needs notices; GPL/AGPL
  sources are principles-only. See docs/SKILLS_RESEARCH.md.
- Verify with `flutter analyze` + `flutter test` when SDK exists;
  otherwise state NOT RUN honestly.
