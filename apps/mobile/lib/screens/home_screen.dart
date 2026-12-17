import 'package:flutter/material.dart';
import '../domain/platform_support.dart';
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
    void open(Widget screen) => Navigator.push(
        context, MaterialPageRoute(builder: (_) => screen));
    return Scaffold(
      appBar: AppBar(title: const Text('SafeDrive AI')),
      body: LayoutBuilder(builder: (context, constraints) {
        // Desktop window / tablet: card grid. Phone: simple list.
        if (PlatformSupport.isWideLayout(constraints.maxWidth)) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: GridView.count(
                crossAxisCount: 3,
                padding: const EdgeInsets.all(24),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.6,
                children: [
                  const Card(
                    child: ListTile(
                      title: Text('Advisory only'),
                      subtitle: Text(
                          'This prototype never controls the vehicle. '
                          'Camera works without a watch.'),
                    ),
                  ),
                  for (final (title, icon, screen) in items)
                    Card(
                      child: InkWell(
                        onTap: () => open(screen),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [Icon(icon, size: 36), Text(title)],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }
        return ListView(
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
                onTap: () => open(screen),
              ),
          ],
        );
      }),
    );
  }
}
