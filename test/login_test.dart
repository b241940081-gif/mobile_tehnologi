import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tusgo_v2/screens/auth/login_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> openLogin(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
  }

  Future<void> submitLogin(WidgetTester tester) async {
    final button = find.text('Нэвтрэх').last;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }

  group('TusGo Login UI Tests (no Firebase)', () {
    testWidgets('Login screen shows all three roles', (tester) async {
      await openLogin(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Customer'), findsOneWidget);
      expect(find.text('Provider'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
    });

    testWidgets('Empty form shows validation errors', (tester) async {
      await openLogin(tester);
      await submitLogin(tester);

      expect(find.text('Зөв и-мэйл оруулна уу'), findsOneWidget);
      expect(
        find.text('Нууц үг хамгийн багадаа 6 тэмдэгт байна'),
        findsOneWidget,
      );
    });

    testWidgets('Invalid email is rejected locally', (tester) async {
      await openLogin(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'invalid-email');
      await tester.enterText(fields.at(1), '123456');
      await submitLogin(tester);

      expect(find.text('Зөв и-мэйл оруулна уу'), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Short password is rejected locally', (tester) async {
      await openLogin(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'test@example.com');
      await tester.enterText(fields.at(1), '123');
      await submitLogin(tester);

      expect(
        find.text('Нууц үг хамгийн багадаа 6 тэмдэгт байна'),
        findsOneWidget,
      );
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    for (final selectedRole in <String>['Customer', 'Provider', 'Admin']) {
      testWidgets('$selectedRole role can be selected', (tester) async {
        await openLogin(tester);
        await tester.tap(find.text(selectedRole));
        await tester.pump();

        // Role selection alone must never sign the user in.
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.text('Нэвтрэх'), findsWidgets);
      });
    }

    testWidgets('Password visibility can be toggled', (tester) async {
      await openLogin(tester);

      expect(
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
        isTrue,
      );

      await tester.tap(find.byTooltip('Нууц үг харах'));
      await tester.pump();

      expect(
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
        isFalse,
      );
    });
  });
}
