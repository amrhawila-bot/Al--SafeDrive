import 'package:flutter/material.dart';

class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});
  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _camera = false;
  bool _health = false;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Consent & privacy')),
      body: ListView(children: [
        const ListTile(
          title: Text('Local-first, no video upload by default'),
          subtitle: Text('Wearable data is context only, never a '
              'medical diagnosis or sole safety trigger.'),
        ),
        SwitchListTile(
          title: const Text('Camera driver monitoring'),
          value: _camera,
          onChanged: (v) => setState(() => _camera = v),
        ),
        SwitchListTile(
          title: const Text('Wearable health context (optional)'),
          value: _health,
          onChanged: (v) => setState(() => _health = v),
        ),
      ]),
    );
  }
}
