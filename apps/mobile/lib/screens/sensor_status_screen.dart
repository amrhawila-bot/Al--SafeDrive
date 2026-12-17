import 'package:flutter/material.dart';

/// Honest availability states; nothing is fabricated.
class SensorStatusScreen extends StatelessWidget {
  const SensorStatusScreen({super.key});
  @override
  Widget build(BuildContext context) {
    const rows = [
      ('Camera', 'Checked on Camera screen'),
      ('Wearable / watch', 'Not connected (Phase 2: Health Connect)'),
      ('Heart rate', 'Unavailable - no source authorized'),
      ('Sleep / SpO2 / temperature', 'Unavailable - device dependent'),
      ('Motion sensors', 'Planned Phase 5'),
      ('Backend', 'Offline by design; local-first'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Sensor status')),
      body: ListView(
        children: [
          for (final (name, state) in rows)
            ListTile(title: Text(name), subtitle: Text(state)),
        ],
      ),
    );
  }
}
