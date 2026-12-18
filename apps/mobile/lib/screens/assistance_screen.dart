import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../ui/app_theme.dart';

/// Roadside assistance: honest, working actions only. No service
/// provider is connected, so each card opens the phone dialer with
/// the real Egyptian emergency number instead of pretending a
/// request was sent.
class AssistanceScreen extends StatelessWidget {
  const AssistanceScreen({super.key});

  static const _dial = MethodChannel('safedrive/dial');

  Future<void> _call(BuildContext context, String number) async {
    var opened = false;
    try {
      opened = await _dial.invokeMethod<bool>(
              'dial', {'number': number}) ??
          false;
    } on PlatformException {
      opened = false;
    } on MissingPluginException {
      opened = false;
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('اتصل بنفسك على $number')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = <(String, String, IconData, String)>[
      ('طوارئ الشرطة', 'حادث أو خطر على الطريق', Icons.local_police_rounded, '122'),
      ('الإسعاف', 'إصابة تحتاج مساعدة طبية', Icons.medical_services_rounded, '123'),
      ('المطافي', 'حريق في المركبة أو الطريق', Icons.fire_truck_rounded, '180'),
      ('كاوتش فاضي', 'اتصل بالشرطة لطلب مساعدة الطريق', Icons.tire_repair_rounded, '122'),
      ('البنزين خلص', 'اتصل بالشرطة لطلب مساعدة الطريق', Icons.local_gas_station_rounded, '122'),
      ('بطارية / وصلة', 'اتصل بالشرطة لطلب مساعدة الطريق', Icons.battery_charging_full_rounded, '122'),
      ('ونش سحب', 'اتصل بالشرطة لطلب مساعدة الطريق', Icons.car_repair_rounded, '122'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('مساعدة على الطريق')),
      body: SdBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const SdCard(
                child: Row(children: [
                  SdIconBadge(
                      icon: Icons.info_rounded, color: SdColors.amber),
                  SizedBox(width: 14),
                  Expanded(
                    child: Text(
                        'لا توجد شركة مساعدة متصلة بالتطبيق بعد؛ '
                        'الأزرار تفتح الاتصال بأرقام الطوارئ المصرية '
                        'الحقيقية مباشرة.'),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < items.length; i++) ...[
                SdEntrance(
                  index: i,
                  child: SdCard(
                    child: Row(children: [
                      SdIconBadge(
                          icon: items[i].$3,
                          color: i < 3
                              ? SdColors.danger
                              : SdColors.teal),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(items[i].$1,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium),
                            Text(items[i].$2,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _call(context, items[i].$4),
                        icon: const Icon(Icons.call_rounded, size: 18),
                        label: Text(items[i].$4),
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 46)),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
