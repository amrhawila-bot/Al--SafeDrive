import 'package:flutter/material.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trip reports')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No trips recorded yet. Reports read from the '
              'local SQLite store once trips are logged.'),
        ),
      ),
    );
  }
}
