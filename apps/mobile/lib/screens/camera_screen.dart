import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../ui/app_theme.dart';

/// Camera preview with graceful Arabic fallback for denied/missing camera.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  String _status = 'بنطلب إذن الكاميرا…';
  bool _denied = false;

  @override void initState() { super.initState(); _init(); }

  Future<void> _init() async {
    final perm = await Permission.camera.request();
    if (!mounted) return;
    if (!perm.isGranted) {
      setState(() { _denied = true;
        _status = 'إذن الكاميرا مرفوض، فمراقبة السائق مش متاحة دلوقتي، '
            'وباقي الخدمات شغالة. فعّل الإذن من إعدادات الجهاز '
            '(على ويندوز: الإعدادات ← الخصوصية والأمان ← الكاميرا).'; });
      return;
    }
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() => _status = 'مش لاقيين كاميرا على الجهاز ده.');
        return;
      }
      final front = cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => cameras.first);
      _controller = CameraController(front, ResolutionPreset.medium,
          enableAudio: false);
      await _controller!.initialize();
      if (mounted) { setState(() => _status = 'الكاميرا جاهزة'); }
    } catch (_) {
      if (mounted) { setState(() =>
          _status = 'الكاميرا غير متاحة حاليًا على هذا الجهاز.'); }
    }
  }

  @override void dispose() { _controller?.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized;
    return SdScaffold(
      title: 'معاينة الكاميرا',
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Expanded(child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: SdColors.surface,
              border: Border.all(
                  color: SdColors.teal.withValues(alpha: .35), width: 1.5),
              boxShadow: [BoxShadow(
                  color: SdColors.teal.withValues(alpha: .14),
                  blurRadius: 32, offset: const Offset(0, 16))],
            ),
            child: ready
                ? Center(child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: AspectRatio(aspectRatio: c.value.aspectRatio,
                        child: CameraPreview(c))))
                : Center(child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SdIconBadge(
                          icon: _denied ? Icons.videocam_off_rounded
                              : Icons.videocam_rounded,
                          color: _denied ? SdColors.amber : SdColors.teal),
                      const SizedBox(height: 16),
                      Text(_status, textAlign: TextAlign.center,
                          style: const TextStyle(height: 1.6)),
                      if (_denied) ...[
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: () async {
                            await openAppSettings();
                          },
                          icon: const Icon(Icons.settings_rounded),
                          label: const Text('فتح إعدادات الجهاز'),
                        ),
                      ],
                    ]))),
          )),
          const SizedBox(height: 16),
          SdCard(child: Row(children: [
            Icon(ready ? Icons.check_circle_rounded : Icons.info_rounded,
                color: ready ? SdColors.teal : SdColors.amber),
            const SizedBox(width: 10),
            Expanded(child: Text(ready
                ? 'الكاميرا جاهزة. ثبّت الموبايل بحيث وجهك واضح وفي '
                  'منتصف الكادر، ومن غير ما يحجب رؤيتك للطريق.'
                : _status)),
          ])),
        ]),
      ),
    );
  }
}
