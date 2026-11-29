import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tusgo_v2/screens/welcome/welcome_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('TusGo welcome screen renders inside MaterialApp', (
    tester,
  ) async {
    // Test presentation without triggering Firebase-backed AuthGate.
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Эхлэх'), findsOneWidget);
  });
}
