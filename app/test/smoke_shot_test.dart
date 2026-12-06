import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('smoke', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: Text('سلام')))));
    await tester.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/smoke.png'));
  });
}
