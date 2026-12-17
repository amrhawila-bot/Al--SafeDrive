import 'package:flutter/material.dart';
import 'camera_screen.dart';
import 'consent_screen.dart';
import 'reports_screen.dart';
import 'sensor_status_screen.dart';
import 'trip_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final items = <(String, IconData, Widget)>[
      ('Consent & privacy', Icons.privacy_tip, const ConsentScreen()),
      ('Trip', Icons.directions_car, const TripScreen()),
      ('Camera preview', Icons.camera_alt, const CameraScreen()),
      ('Sensor status', Icons.sensors, const SensorStatusScreen()),
      ('Trip reports', Icons.assessment, const ReportsScreen()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('SafeDrive AI')),
      body: ListView(
        children: [
          const ListTile(
            title: Text('Advisory only'),
            subtitle: Text(
                'This prototype never controls the vehicle. '
                'Camera works without a watch.'),
          ),
          for (final (title, icon, screen) in items)
            ListTile(
              leading: Icon(icon),
              title: Text(title),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => screen)),
            ),
        ],
      ),
    );
  }
}
