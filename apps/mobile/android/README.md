# Android — Phase 2 Health Connect

Bridge: `app/src/main/kotlin/com/safedrive/ai/HealthConnectManager.kt`
(read-only: heart rate, steps, sleep, SpO2, skin temperature where
supported). Channel: `safedrive/health` (status/requestPermissions/
readLatest), Dart side: `lib/data/health_bridge.dart`.

Platform folders are NOT generated yet (no Flutter SDK on build
machine). After installing Flutter:

    cd apps/mobile && flutter create . && flutter pub get

Then wire manually (flutter create will not do this):
1. `android/app/build.gradle`: add
   `implementation("androidx.health.connect:connect-client:1.1.0")`
   (1.1.0+ needs compileSdk 36 + AGP 8.9.1+; pin per official docs:
   developer.android.com/health-and-fitness/health-connect/get-started)
   and coroutines: `implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")`
2. `AndroidManifest.xml`: declare read permissions
   READ_HEART_RATE, READ_STEPS, READ_SLEEP, READ_OXYGEN_SATURATION,
   READ_SKIN_TEMPERATURE (android.permission.health.*), the
   `<queries>` package `com.google.android.apps.healthdata`, and a
   permissions-rationale activity-alias
   (androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE).
   Camera permission also declared here.
3. MainActivity: register MethodChannel `safedrive/health`:
   status -> availability + permissionState; requestPermissions ->
   PermissionController.createRequestPermissionResultContract()
   launched with HealthConnectManager.READ_PERMISSIONS;
   readLatest -> manager.readLatest(hours). Run suspend calls in
   lifecycleScope.
4. minSdk: Health Connect needs Android 14+ integrated or
   Android 8.0+ (API 26) with the Health Connect app installed.

Test on a real Android phone with Samsung Health writing to Health
Connect: grant/deny permissions, verify readings + stale handling.
NOT RUN yet: no Flutter/Android SDK on build machine.
