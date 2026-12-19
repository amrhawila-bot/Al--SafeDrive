import 'dart:io' show Platform;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:permission_handler/permission_handler.dart';
import '../data/trip_service.dart';
import '../domain/drowsiness_monitor.dart';
import '../domain/yuv420_to_nv21.dart';
import '../ui/app_theme.dart';

/// Live driver monitoring: front camera + on-device ML Kit face
/// detection (Android/iOS). No frames leave the device, no video
/// is recorded. Alerts are advisory only.
class DriverMonitor extends StatefulWidget {
  const DriverMonitor({super.key});
  @override
  State<DriverMonitor> createState() => _DriverMonitorState();
}

class _DriverMonitorState extends State<DriverMonitor> {
  CameraController? _cam;
  CameraDescription? _desc;
  FaceDetector? _detector;
  final _monitor = DrowsinessMonitor();
  bool _busy = false;
  String _status = 'بنجهّز كاميرا المراقبة…';
  MonitorAlert _alert = MonitorAlert.none;
  final Map<MonitorAlert, DateTime> _lastWarnAt = {};
  DateTime? _lastFrameAt;
  DateTime? _lastUiAt;
  String _diag = 'لسه ما وصلتش إطارات من الكاميرا';
  int _frames = 0;
  bool _faceFound = false;
  double? _eyeOpen;
  double? _headX, _headY;

  bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (!_supported) {
      setState(() => _status = 'مراقبة الوجه متاحة على أندرويد وآيفون بس، '
          'ومش متاحة على المنصة دي.');
      return;
    }
    final perm = await Permission.camera.request();
    if (!mounted) return;
    if (!perm.isGranted) {
      setState(() => _status = 'إذن الكاميرا مرفوض، فمراقبة النعاس مش شغالة. '
          'فعّل الإذن من إعدادات الجهاز.');
      return;
    }
    try {
      final cameras = await availableCameras();
      _desc = cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => cameras.first);
      _cam = CameraController(_desc!, ResolutionPreset.medium,
          enableAudio: false,
          // Android cameras (Samsung included) commonly deliver
          // YUV_420_888 (raw 35, 3 planes) even when NV21 is
          // requested; ask for yuv420 explicitly and convert to
          // NV21 for ML Kit in _input().
          imageFormatGroup: Platform.isAndroid
              ? ImageFormatGroup.yuv420
              : ImageFormatGroup.bgra8888);
      await _cam!.initialize();
      try {
        await _cam!.setExposureMode(ExposureMode.auto);
        await _cam!.setFocusMode(FocusMode.auto);
      } catch (_) {}
      _detector = FaceDetector(
          options: FaceDetectorOptions(
        enableClassification: true,
        performanceMode: FaceDetectorMode.accurate,
        enableContours: true,
        minFaceSize: 0.08,
      ));
      await _cam!.startImageStream(_onFrame);
      if (mounted) {
        setState(() => _status = 'المراقبة شغالة — خليك في الكادر');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'الكاميرا غير متاحة حاليًا.');
      }
    }
  }

  InputImage? _input(CameraImage image) {
    final cam = _cam, desc = _desc;
    if (cam == null || desc == null) return null;
    // Resolve frame bytes into a format ML Kit accepts.
    // Android: NV21 single plane passes through; YUV_420_888
    // (raw 35, 3 planes Y/U/V) is converted to NV21 honouring
    // row/pixel strides. iOS: BGRA8888 single plane.
    final Uint8List bytes;
    final InputImageFormat format;
    final int bytesPerRow;
    if (Platform.isAndroid &&
        image.format.group == ImageFormatGroup.yuv420 &&
        image.planes.length == 3) {
      final y = image.planes[0], u = image.planes[1], v = image.planes[2];
      try {
        bytes = yuv420ToNv21(
          width: image.width,
          height: image.height,
          yPlane: y.bytes,
          uPlane: u.bytes,
          vPlane: v.bytes,
          yRowStride: y.bytesPerRow,
          uRowStride: u.bytesPerRow,
          vRowStride: v.bytesPerRow,
          yPixelStride: y.bytesPerPixel ?? 1,
          uPixelStride: u.bytesPerPixel ?? 1,
          vPixelStride: v.bytesPerPixel ?? 1,
        );
      } on ArgumentError {
        return null;
      }
      format = InputImageFormat.nv21;
      bytesPerRow = image.width;
    } else {
      final rawFormat = InputImageFormatValue.fromRawValue(image.format.raw);
      if (rawFormat == null) return null;
      if (Platform.isAndroid && rawFormat != InputImageFormat.nv21) {
        return null;
      }
      if (Platform.isIOS && rawFormat != InputImageFormat.bgra8888) {
        return null;
      }
      if (image.planes.length != 1) return null;
      bytes = image.planes.first.bytes;
      format = rawFormat;
      bytesPerRow = image.planes.first.bytesPerRow;
    }
    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(desc.sensorOrientation);
    } else {
      const orientations = {
        DeviceOrientation.portraitUp: 0,
        DeviceOrientation.landscapeLeft: 90,
        DeviceOrientation.portraitDown: 180,
        DeviceOrientation.landscapeRight: 270,
      };
      final comp = orientations[cam.value.deviceOrientation] ?? 0;
      final deg = desc.lensDirection == CameraLensDirection.front
          ? (desc.sensorOrientation + comp) % 360
          : (desc.sensorOrientation - comp + 360) % 360;
      rotation = InputImageRotationValue.fromRawValue(deg);
    }
    if (rotation == null) return null;
    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: bytesPerRow,
      ),
    );
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_busy || _detector == null) return;
    // Performance: process at most ~8 frames/sec. Converting and
    // running ML Kit on every camera frame heated the phone and
    // starved the UI; 8 fps is plenty for a 1.2s closure alert.
    final nowFrame = DateTime.now();
    if (_lastFrameAt != null &&
        nowFrame.difference(_lastFrameAt!) <
            const Duration(milliseconds: 125)) {
      return;
    }
    _lastFrameAt = nowFrame;
    final input = _input(image);
    if (input == null) {
      _frames++;
      if (mounted) {
        setState(() => _diag =
            'تشخيص: إطار غير مدعوم (${image.format.group} · raw=${image.format.raw} · planes=${image.planes.length} · ${image.width}×${image.height}) — المراقبة مش شغالة على الصيغة دي');
      }
      return;
    }
    _busy = true;
    try {
      final faces = await _detector!.processImage(input);
      double? eyeOpen;
      double? headX, headY;
      if (faces.isNotEmpty) {
        final f = faces.first;
        final l = f.leftEyeOpenProbability;
        final r = f.rightEyeOpenProbability;
        // Both eyes must be measured; one missing/noisy eye means
        // unknown state, not "closed".
        final eyes = (l != null && r != null) ? [l, r] : <double>[];
        // More-open eye = awake evidence: sleep closes both,
        // glare/shadow often ruins only one.
        final probability = eyes.isEmpty
            ? null
            : eyes.reduce((a, b) => a > b ? a : b);
        final contourRatios = <double>[];
        for (final type in [
          FaceContourType.leftEye,
          FaceContourType.rightEye,
        ]) {
          final points = f.contours[type]?.points;
          if (points == null || points.length < 4) continue;
          var minX = points.first.x, maxX = points.first.x;
          var minY = points.first.y, maxY = points.first.y;
          for (final point in points) {
            if (point.x < minX) minX = point.x;
            if (point.x > maxX) maxX = point.x;
            if (point.y < minY) minY = point.y;
            if (point.y > maxY) maxY = point.y;
          }
          final width = maxX - minX;
          if (width <= 0) continue;
          contourRatios.add((maxY - minY) / width);
        }
        eyeOpen = eyeOpenEstimate(
            probability: probability,
            contourRatio: contourRatios.isEmpty
                ? null
                : contourRatios.reduce((a, b) => a + b) /
                    contourRatios.length);
        headX = f.headEulerAngleX;
        headY = f.headEulerAngleY;
        // Eye probability is unreliable at extreme head angles:
        // treat as unknown there instead of false-alerting.
        if ((headX != null && headX.abs() > 35) ||
            (headY != null && headY.abs() > 40)) {
          eyeOpen = null;
        }
      }
      final alert = _monitor.add(
        now: DateTime.now(),
        faceFound: faces.isNotEmpty,
        eyeOpen: eyeOpen,
        headX: headX,
        headY: headY,
      );
      if (!mounted) return;
      _frames++;
      final diag = _monitor.isCalibrating && faces.isNotEmpty
          ? 'تشخيص: بنعاير عينيك المفتوحة… خليك باصص قدامك ثواني'
          : faces.isEmpty
          ? 'تشخيص: الكاميرا شغالة ($_frames إطار) لكن مفيش وجه مكتشف — قرّب وجهك وخلّي الإضاءة قدامك'
          : 'تشخيص: وجه مكتشف ✓ · احتمال العين مفتوحة: ${eyeOpen == null ? 'غير متاح من الكاميرا' : '${(eyeOpen * 100).round()}%'} · إطارات: $_frames';
      final nowUi = DateTime.now();
      final uiDue = _lastUiAt == null ||
          nowUi.difference(_lastUiAt!) >=
              const Duration(milliseconds: 500);
      if (alert != _alert || uiDue) {
        _lastUiAt = nowUi;
        setState(() {
          _alert = alert;
          _diag = diag;
          _faceFound = faces.isNotEmpty;
          _eyeOpen = eyeOpen;
          _headX = headX;
          _headY = headY;
        });
      }
      if (alert != MonitorAlert.none) _warn();
    } catch (e) {
      if (mounted) setState(() => _diag = 'تشخيص: خطأ معالجة إطار: $e');
    } finally {
      _busy = false;
    }
  }

  void _warn() {
    // One consistent tone for every alert; only the repeat rate
    // differs. Eyes-closed/head-down repeat while they persist;
    // no-face/head-turned are mostly setup issues, so they must
    // not nag every couple of seconds.
    final cooldown = switch (_alert) {
      MonitorAlert.eyesClosed ||
      MonitorAlert.headDown =>
        const Duration(seconds: 7),
      MonitorAlert.headTurned => const Duration(seconds: 20),
      MonitorAlert.noFace => const Duration(seconds: 30),
      MonitorAlert.none => Duration.zero,
    };
    final now = DateTime.now();
    final last = _lastWarnAt[_alert];
    if (last != null && now.difference(last) < cooldown) return;
    _lastWarnAt[_alert] = now;
    if (_alert == MonitorAlert.eyesClosed) {
      TripService.speak('اصحى واركن على جنب', urgent: true);
    } else if (_alert == MonitorAlert.headDown) {
      TripService.speak('انتبه، راسك نازلة، ركز في الطريق', urgent: true);
    } else {
      TripService.beep();
    }
    HapticFeedback.vibrate();
  }

  String get _alertText => switch (_alert) {
        MonitorAlert.eyesClosed => 'اصحى واركن على جنب',
        MonitorAlert.headDown => 'انتبه! راسك نازلة — ركّز في الطريق',
        MonitorAlert.headTurned => 'انتبه! بص قدامك على الطريق',
        MonitorAlert.noFace => 'مش شايفين وجهك — عدّل الكاميرا',
        MonitorAlert.none => _status,
      };

  @override
  void dispose() {
    _cam?.stopImageStream().catchError((_) {});
    _cam?.dispose();
    _detector?.close();
    super.dispose();
  }

  Widget _indicator(String label, String value, bool ok, bool warn) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: warn
                ? SdColors.danger.withOpacity(.20)
                : SdColors.surface.withOpacity(.85),
            border: Border.all(
                color: warn
                    ? SdColors.danger
                    : ok
                        ? SdColors.teal.withOpacity(.55)
                        : Colors.white24),
          ),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.circle,
                  size: 9,
                  color: warn
                      ? SdColors.danger
                      : ok
                          ? SdColors.teal
                          : SdColors.muted),
              const SizedBox(width: 6),
              Text(label,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
            const SizedBox(height: 4),
            Text(value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: SdColors.muted, fontSize: 12)),
          ]),
        ),
      );

  Widget _indicators() {
    final eye = _eyeOpen;
    final closed = eye != null && eye < _monitor.effectiveClosedThreshold;
    final headBad = (_headX != null && _headX! < -28) ||
        (_headY != null && _headY!.abs() > 50);
    return Column(children: [
      Row(children: [
        _indicator('الوجه', _faceFound ? 'مكتشف ✓' : 'مش ظاهر',
            _faceFound, !_faceFound && _frames > 0),
        const SizedBox(width: 10),
        _indicator(
            'العين',
            eye == null
                ? 'غير متاحة'
                : closed
                    ? 'مقفولة ${(eye * 100).round()}%'
                    : 'مفتوحة ${(eye * 100).round()}%',
            eye != null && !closed,
            closed),
        const SizedBox(width: 10),
        _indicator(
            'الرأس',
            _headX == null
                ? 'غير متاحة'
                : headBad
                    ? 'نازلة/ملفوفة'
                    : 'مستقيمة',
            _headX != null && !headBad,
            headBad),
      ]),
      if (_monitor.closedProgress > 0) ...[
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: _monitor.closedProgress,
            minHeight: 7,
            backgroundColor: Colors.white.withOpacity(0.10),
            color: SdColors.danger,
          ),
        ),
        const SizedBox(height: 4),
        const Text('العين مقفولة… التحذير هيطلع لو استمرت',
            style: TextStyle(color: SdColors.danger, fontSize: 12)),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final cam = _cam;
    final ready = cam != null && cam.value.isInitialized;
    final danger =
        _alert == MonitorAlert.eyesClosed || _alert == MonitorAlert.headDown;
    return Column(children: [
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: SdColors.surface,
          border: Border.all(
              color: danger ? SdColors.danger : SdColors.teal,
              width: danger ? 3 : 1.5),
        ),
        child: ready
            ? AspectRatio(
                // CameraController.aspectRatio is sensor-landscape
                // (e.g. 16:9); in portrait the displayed preview is
                // the reciprocal, otherwise the face looks squeezed.
                aspectRatio:
                    MediaQuery.of(context).orientation == Orientation.portrait
                        ? 1 / cam.value.aspectRatio
                        : cam.value.aspectRatio,
                child: CameraPreview(cam))
            : Padding(
                padding: const EdgeInsets.all(28),
                child: Text(_status, textAlign: TextAlign.center)),
      ),
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        label: _alertText,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: danger
                ? SdColors.danger.withOpacity(.22)
                : SdColors.surface.withOpacity(.85),
            border:
                Border.all(color: danger ? SdColors.danger : Colors.white24),
          ),
          child: Row(children: [
            Icon(
                danger ? Icons.warning_amber_rounded : Icons.visibility_rounded,
                color: danger ? SdColors.danger : SdColors.teal,
                size: 30),
            const SizedBox(width: 12),
            Expanded(
                child: Text(_alertText,
                    style: TextStyle(
                        fontSize: danger ? 19 : 15,
                        fontWeight: FontWeight.w900,
                        color: danger ? Colors.white : SdColors.text))),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      _indicators(),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () {
              _monitor.resetCalibration();
              setState(() => _diag =
                  'بنعاير الإضاءة… خلي عينيك مفتوحة وباصص قدامك ثواني');
            },
            icon: const Icon(Icons.light_mode_rounded),
            label: const Text('معايرة الإضاءة'),
          ),
          OutlinedButton.icon(
            onPressed: () => TripService.enterPictureInPicture(),
            icon: const Icon(Icons.picture_in_picture_alt_rounded),
            label: const Text('تصغير الكاميرا'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(_diag,
          textAlign: TextAlign.center,
          style: const TextStyle(color: SdColors.muted, fontSize: 12)),
    ]);
  }
}
