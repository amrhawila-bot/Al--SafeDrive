import 'package:flutter/material.dart';
import '../ui/app_theme.dart';
import 'driver_monitor.dart';

/// Camera preview that actually runs driver monitoring, so closing
/// the eyes here produces the same live diagnostic and warning as
/// during a trip. No frames leave the device.
class CameraScreen extends StatelessWidget {
  const CameraScreen({super.key});

  @override
  Widget build(BuildContext context) => SdScaffold(
        title: 'معاينة ومراقبة الكاميرا',
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: const [
            DriverMonitor(),
            SizedBox(height: 16),
            SdCard(
              child: Row(children: [
                Icon(Icons.info_rounded, color: SdColors.cyan),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'ثبّت الموبايل بحيث وجهك واضح وفي منتصف الكادر ومن غير ما يحجب رؤيتك للطريق. '
                    'اقفل عينيك ثانيتين للتجربة وهتسمع التحذير. '
                    'ملحوظة: أندرويد بيقيّد الكاميرا في الخلفية، فمراقبة الوجه مضمونة والتطبيق مفتوح والشاشة شغالة بس.',
                    style: TextStyle(height: 1.6),
                  ),
                ),
              ]),
            ),
          ],
        ),
      );
}
