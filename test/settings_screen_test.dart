import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/providers/notification_provider.dart';
import 'package:lendy/screens/settings_screen.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('logout confirmation is styled and Cancel keeps settings open', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider.forTesting(),
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    expect(tester.getSize(find.byKey(const Key('simple-header'))).height, 72);
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('logout-confirmation-dialog')), findsOneWidget);
    expect(
      find.text('Are you sure you want to log out of your account?'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.logout_rounded), findsNothing);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('logout-confirmation-dialog')), findsNothing);
    expect(find.text('Logout'), findsOneWidget);
  });

  testWidgets('settings destinations use no page transition animation', (
    tester,
  ) async {
    final auth = AuthProvider.forTesting();
    final notifications = NotificationProvider();
    addTearDown(auth.dispose);
    addTearDown(notifications.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: notifications),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    await tester.tap(find.text('Notification'));
    await tester.pump();

    expect(find.text('Push notification'), findsOneWidget);
    expect(find.byType(FadeTransition), findsNothing);
  });
}
