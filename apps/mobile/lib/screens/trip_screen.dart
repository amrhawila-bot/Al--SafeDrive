import 'package:flutter/material.dart';
import '../domain/vehicle_profile.dart';

class TripScreen extends StatefulWidget {
  const TripScreen({super.key});
  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  VehicleProfile _profile = vehicleProfiles.first;
  bool _running = false;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trip')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DropdownButton<VehicleProfile>(
            value: _profile,
            items: vehicleProfiles
                .map((p) => DropdownMenuItem(value: p, child: Text(p.name)))
                .toList(),
            onChanged: (p) => setState(() => _profile = p!),
          ),
          Text('Signals: ${_profile.supportedSignals.join(', ')}'),
          Text('Limitations: ${_profile.limitations.join(', ')}'),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => setState(() => _running = !_running),
            child: Text(_running ? 'End trip' : 'Start trip'),
          ),
          if (_running)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Text('Trip running (Phase 1 skeleton; '
                  'alerts arrive in Phase 3).'),
            ),
        ]),
      ),
    );
  }
}
