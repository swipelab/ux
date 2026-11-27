import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ux/keyboard.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('with interactive dismiss on, a tapped text field raises the '
      'keyboard and XKeyboard reads its height', (tester) async {
    final keyboard = XKeyboard.instance..enableInteractiveDismiss();
    addTearDown(keyboard.disableInteractiveDismiss);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: TextField())),
      ),
    );

    await tester.tap(find.byType(TextField));
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (keyboard.height == 0 && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(keyboard.systemHeight, greaterThan(0));
    expect(keyboard.height, greaterThan(0));
  });
}
