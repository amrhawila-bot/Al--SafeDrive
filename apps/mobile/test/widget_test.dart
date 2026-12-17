import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/main.dart';

void main() {
  testWidgets('home shows advisory notice and navigation', (tester) async {
    await tester.pumpWidget(const SafeDriveApp());
    expect(find.text('SafeDrive AI'), findsWidgets);
    expect(find.text('Advisory only'), findsOneWidget);
    expect(find.text('Sensor status'), findsOneWidget);
  });
}
