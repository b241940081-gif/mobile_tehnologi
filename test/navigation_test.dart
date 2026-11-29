import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tusgo_v2/screens/auth/login_screen.dart';
import 'package:tusgo_v2/screens/welcome/welcome_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Welcome screen navigates to Login screen', (tester) async {
    // Test only the welcome-to-login navigation. The full TusGoApp starts
    // AuthGate, which requires a Firebase test environment.
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Эхлэх'), findsOneWidget);

    await tester.ensureVisible(find.text('Эхлэх'));
    await tester.tap(find.text('Эхлэх'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(WelcomeScreen), findsNothing);
  });
}
