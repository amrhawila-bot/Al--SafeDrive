import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Camera preview with graceful fallback for denied/missing camera.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  String _status = 'Requesting camera permission...';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final perm = await Permission.camera.request();
    if (!perm.isGranted) {
      setState(() => _status = 'Camera permission denied. '
          'Monitoring unavailable; other features still work. '
          'On Windows check Settings > Privacy & security > Camera.');
      return;
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _status = 'No camera found on this device.');
        return;
      }
      final front = cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => cameras.first);
      _controller =
          CameraController(front, ResolutionPreset.medium, enableAudio: false);
      await _controller!.initialize();
      if (mounted) setState(() => _status = 'Camera ready');
    } catch (e) {
      setState(() => _status = 'Camera unavailable: $e');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Camera preview')),
      body: c != null && c.value.isInitialized
          // Desktop webcam: centered, capped width, keep aspect ratio.
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: AspectRatio(
                  aspectRatio: c.value.aspectRatio,
                  child: CameraPreview(c),
                ),
              ),
            )
          : Center(child: Padding(
              padding: const EdgeInsets.all(24), child: Text(_status))),
    );
  }
}
