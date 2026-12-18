import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/main.dart';

void main() {
  testWidgets('Arabic RTL home shows hero and services', (tester) async {
    await tester.pumpWidget(const SafeDriveApp());
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('SafeDrive AI'), findsOneWidget);
    expect(find.text('ابدأ رحلتك الآن'), findsOneWidget);
    expect(find.text('خدمات السلامة'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('حالة الحساسات'), 220);
    expect(find.text('حالة الحساسات'), findsOneWidget);
    final dir = Directionality.of(
        tester.element(find.text('ابدأ رحلتك الآن')));
    expect(dir, TextDirection.rtl);
  });
}
