import 'package:flutter/material.dart';
import '../data/health_bridge.dart';

/// Honest availability states; nothing is fabricated.
/// Wearable readings are context only, never a diagnosis.
class SensorStatusScreen extends StatefulWidget {
  const SensorStatusScreen({super.key});
  @override
  State<SensorStatusScreen> createState() => _SensorStatusScreenState();
}

class _SensorStatusScreenState extends State<SensorStatusScreen> {
  final _bridge = HealthBridge();
  HealthStatus? _status;
  List<HealthReading> _readings = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final status = await _bridge.status();
    final readings = status.permission == HealthPermission.granted
        ? await _bridge.readLatest()
        : const <HealthReading>[];
    if (!mounted) return;
    setState(() {
      _status = status;
      _readings = readings;
      _loading = false;
    });
  }

  Future<void> _request() async {
    await _bridge.requestPermissions();
    await _refresh();
  }

  String _statusText(HealthStatus s) {
    final avail = switch (s.availability) {
      HealthAvailability.available => 'Available',
      HealthAvailability.unavailable => 'Unavailable on this device',
      HealthAvailability.updateRequired => 'Provider update required',
      HealthAvailability.unknown => 'Unknown',
    };
    final perm = switch (s.permission) {
      HealthPermission.granted => 'permission granted',
      HealthPermission.denied => 'permission denied',
      HealthPermission.notRequested => 'permission not requested',
      HealthPermission.unknown => 'permission unknown',
    };
    return '${s.platform}: $avail, $perm'
        '${s.detail != null ? ' (${s.detail})' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc();
    return Scaffold(
      appBar: AppBar(title: const Text('Sensor status')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                const ListTile(
                    title: Text('Camera'),
                    subtitle: Text('Checked on Camera screen')),
                ListTile(
                  title: const Text('Wearable health data'),
                  subtitle:
                      Text(_status == null ? 'Unknown' : _statusText(_status!)),
                  trailing: (_status?.permission != HealthPermission.granted)
                      ? TextButton(
                          onPressed: _request, child: const Text('Request'))
                      : IconButton(
                          icon: const Icon(Icons.refresh),
                          onPressed: _refresh),
                ),
                if (_readings.isEmpty)
                  const ListTile(
                    title: Text('Latest readings'),
                    subtitle: Text(
                        'None available (missing, denied, or unsupported)'),
                  )
                else
                  for (final r in _readings)
                    ListTile(
                      title: Text('${r.type}: ${r.value} ${r.unit}'),
                      subtitle: Text(
                          '${r.source} · ${r.timestamp.toIso8601String()} · '
                          'quality: ${r.qualityAt(now).name}'),
                    ),
                const ListTile(
                    title: Text('Motion sensors'),
                    subtitle: Text('Planned Phase 5')),
                const ListTile(
                    title: Text('Backend'),
                    subtitle: Text('Offline by design; local-first')),
              ],
            ),
    );
  }
}
