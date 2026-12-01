import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/screens/forgot_password_screen.dart';
import 'package:lendy/screens/login_screen.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('forgot password page fits the reference mobile viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider.forTesting(),
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(top: 24, bottom: 24),
              viewPadding: EdgeInsets.only(top: 24, bottom: 24),
            ),
            child: ForgotPasswordScreen(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Forgot password?'), findsOneWidget);
    expect(
      find.text(
        'Enter the email linked to your account and\n'
        'we’ll email you a reset link.',
      ),
      findsOneWidget,
    );
    expect(find.text('you@example.com'), findsOneWidget);
    expect(find.text('Send reset link'), findsOneWidget);
    expect(
      find.textContaining('Use the email linked to your account.'),
      findsOneWidget,
    );
    expect(find.text('Back to sign in'), findsOneWidget);
    expect(find.byIcon(Icons.send_outlined), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);

    final resetButtonFinder = find.byKey(
      const Key('forgot-password-send-button'),
    );
    final resetButton = tester.widget<FilledButton>(resetButtonFinder);
    final resetButtonShape = resetButton.style!.shape!.resolve({});
    expect(tester.getSize(resetButtonFinder).height, 54);
    expect(resetButtonShape, isA<RoundedRectangleBorder>());
    if (resetButtonShape is RoundedRectangleBorder) {
      expect(resetButtonShape.borderRadius, BorderRadius.circular(8));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('forgot-password email field matches login field sizing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider.forTesting(),
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();
    final loginFieldFinder = find.byType(TextFormField).first;
    final loginFieldSize = tester.getSize(loginFieldFinder);
    final loginTextField = find.descendant(
      of: loginFieldFinder,
      matching: find.byType(TextField),
    );
    final loginFieldDecoration = tester
        .widget<TextField>(loginTextField)
        .decoration!;

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider.forTesting(),
        child: const MaterialApp(home: ForgotPasswordScreen()),
      ),
    );
    await tester.pump();
    final forgotFieldFinder = find.byKey(const Key('forgot-password-email'));
    final forgotPasswordFieldSize = tester.getSize(forgotFieldFinder);
    final forgotTextField = find.descendant(
      of: forgotFieldFinder,
      matching: find.byType(TextField),
    );
    final forgotFieldDecoration = tester
        .widget<TextField>(forgotTextField)
        .decoration!;

    expect(forgotPasswordFieldSize, loginFieldSize);
    expect(
      (forgotFieldDecoration.enabledBorder! as OutlineInputBorder).borderRadius,
      (loginFieldDecoration.enabledBorder! as OutlineInputBorder).borderRadius,
    );
    expect(forgotFieldDecoration.isDense, loginFieldDecoration.isDense);
    expect(forgotFieldDecoration.constraints!.minHeight, 54);
    expect(
      tester
          .getSize(find.byKey(const Key('forgot-password-send-button')))
          .height,
      54,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('reset email still validates the email before sending', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider.forTesting(),
        child: const MaterialApp(home: ForgotPasswordScreen()),
      ),
    );

    await tester.tap(find.byKey(const Key('forgot-password-send-button')));
    await tester.pumpAndSettle();

    expect(find.text('Email is required'), findsOneWidget);
  });
}
