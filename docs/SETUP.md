# Setup
Install Flutter SDK (stable) + Android Studio, then:
  cd apps/mobile && flutter pub get && flutter analyze && flutter test
  flutter run   # real device preferred for camera
Troubleshooting: camera permission denied -> app shows fallback screen;
no watch -> sensor screen shows unavailable, camera still works.
NOT VERIFIED on build machine: no Flutter/Dart SDK was available.

Windows: see apps/mobile/windows/README.md (flutter config --enable-windows-desktop, flutter create --platforms=windows ., flutter run -d windows).
