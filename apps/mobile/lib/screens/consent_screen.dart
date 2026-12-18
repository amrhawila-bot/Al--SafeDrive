import 'package:flutter/material.dart';
import '../data/local_store.dart';
import '../ui/app_theme.dart';

class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});
  @override State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  final _store = LocalStore();
  bool _camera = false, _health = false, _loading = true;
  String? _note;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final scopes = await _store.loadConsent();
      if (!mounted) return;
      setState(() {
        _camera = scopes.contains('camera');
        _health = scopes.contains('health');
        _loading = false;
      });
    } catch (_) {
      if (mounted) { setState(() { _loading = false;
        _note = 'تعذر قراءة الموافقة المحفوظة على هذا الجهاز.'; }); }
    }
  }

  Future<void> _save() async {
    try {
      await _store.saveConsent({
        if (_camera) 'camera', if (_health) 'health'});
      if (mounted) { setState(() => _note = 'تم حفظ اختياراتك على جهازك.'); }
    } catch (_) {
      if (mounted) setState(() => _note = 'تعذر الحفظ على هذا الجهاز.');
    }
  }

  @override Widget build(BuildContext context) => SdScaffold(
    title: 'الموافقة والخصوصية',
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(padding: const EdgeInsets.all(20), children: [
            const SdEntrance(child: SdCard(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                SdIconBadge(icon: Icons.lock_rounded),
                SizedBox(height: 14),
                Text('بياناتك تفضل عندك',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text('المعالجة محلية أولًا، ولا يُرفع فيديو افتراضيًا. '
                    'بيانات الساعة سياق مساعد فقط، وليست تشخيصًا طبيًا '
                    'ولا سببًا وحيدًا لأي تنبيه.'),
              ]))),
            const SizedBox(height: 16),
            SdEntrance(index: 1, child: SdCard(child: Column(children: [
              SwitchListTile(
                secondary: const SdIconBadge(icon: Icons.videocam_rounded),
                title: const Text('مراقبة السائق بالكاميرا'),
                subtitle: const Text('اكتشاف النعاس والتشتت على الجهاز'),
                value: _camera,
                onChanged: (v) { setState(() => _camera = v); _save(); },
              ),
              const Divider(height: 28),
              SwitchListTile(
                secondary: const SdIconBadge(
                    icon: Icons.watch_rounded, color: SdColors.amber),
                title: const Text('سياق صحي من الساعة (اختياري)'),
                subtitle: const Text('نبض ونوم وخطوات — بموافقتك فقط'),
                value: _health,
                onChanged: (v) { setState(() => _health = v); _save(); },
              ),
            ]))),
            if (_note != null) ...[
              const SizedBox(height: 16),
              SdCard(child: Row(children: [
                const Icon(Icons.check_circle_rounded, color: SdColors.teal),
                const SizedBox(width: 10), Expanded(child: Text(_note!)),
              ])),
            ],
          ]),
  );
}
