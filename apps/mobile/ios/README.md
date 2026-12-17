# iOS — Phase 4 HealthKit

Bridge: `Runner/HealthKitManager.swift` (read-only: heart rate,
steps, SpO2, sleep analysis, Apple sleeping wrist temperature
iOS 16+). Channel: `safedrive/health`, Dart: `lib/data/health_bridge.dart`.
Samsung watch compatibility with iPhone is NOT assumed; data comes
from Apple Health sources (e.g. Apple Watch) only.

Requires a Mac with Xcode to build/run; App Store release needs a
paid Apple Developer account (optional, not required for prototype
testing on own device with free provisioning, 7-day limit).

After `flutter create .`:
1. Xcode: Runner target > Signing & Capabilities > + HealthKit
   (adds com.apple.developer.healthkit entitlement).
2. Info.plist: NSHealthShareUsageDescription with a clear reason.
   No NSHealthUpdateUsageDescription (read-only).
3. Add HealthKitManager.swift to Runner target; register
   FlutterMethodChannel `safedrive/health` in AppDelegate:
   status -> isAvailable + permission unknown (HealthKit hides
   read denial), requestPermissions -> manager.requestAuthorization(),
   readLatest -> manager.readLatest(hours).
4. HealthKit is unavailable on iPad/simulator for real data;
   test on a real iPhone.

NOT RUN yet: no Mac/Xcode on build machine.
