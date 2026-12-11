import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/screens/login_screen.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('login page fits the reference mobile viewport', (tester) async {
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

    expect(find.text('Welcome to'), findsOneWidget);
    expect(find.text('Lendy'), findsOneWidget);
    expect(find.text('Your Campus Lending Partner'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Forgot password?')).style?.decoration,
      isNot(TextDecoration.underline),
    );
    expect(tester.takeException(), isNull);
  });
}
