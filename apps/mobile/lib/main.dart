import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() => runApp(const SafeDriveApp());

class SafeDriveApp extends StatelessWidget {
  const SafeDriveApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SafeDrive AI',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal),
      home: const HomeScreen(),
    );
  }
}
