import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/models/equipment_model.dart';
import 'package:lendy/models/user_model.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/providers/equipment_provider.dart';
import 'package:lendy/providers/notification_provider.dart';
import 'package:lendy/providers/request_provider.dart';
import 'package:lendy/screens/profile_screen.dart';
import 'package:lendy/theme/app_colors.dart';
import 'package:provider/provider.dart';

class _TestNavigatorObserver extends NavigatorObserver {
  Route<dynamic>? pushedRoute;
  Route<dynamic>? poppedRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedRoute = route;
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    poppedRoute = route;
    super.didPop(route, previousRoute);
  }
}

void main() {
  late EquipmentProvider equipment;

  test('providers start without preloaded sample data', () async {
    final auth = AuthProvider.forTesting();
    final equipment = EquipmentProvider();
    final requests = RequestProvider(equipment);
    final notifications = NotificationProvider();

    expect(equipment.filteredEquipment, isEmpty);
    expect(requests.requestsForUser('u1'), isEmpty);
    expect(notifications.notifications, isEmpty);
    expect(
      await auth.login('user@example.invalid', 'not-a-real-password'),
      'Invalid email or password.',
    );
  });

  Future<void> pumpProfile(
    WidgetTester tester,
    AuthProvider auth, {
    NavigatorObserver? navigatorObserver,
  }) async {
    equipment = EquipmentProvider();
    final requests = RequestProvider(equipment);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: equipment),
          ChangeNotifierProvider.value(value: requests),
        ],
        child: MaterialApp(
          home: const ProfileScreen(),
          navigatorObservers: [?navigatorObserver],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<AuthProvider> loginFaculty(WidgetTester tester) async {
    final auth = AuthProvider.forTesting(
      currentUser: UserModel(
        id: 'faculty-1',
        fullName: 'Jane Doe',
        email: 'jane.faculty@example.com',
        role: UserRole.faculty,
        idNumber: 'FAC-001',
      ),
    );
    auth.currentUser!.college =
        'College of Information and Technology Education';
    auth.currentUser!.gender = 'Female';
    return auth;
  }

  Future<AuthProvider> loginStudent(WidgetTester tester) async {
    return AuthProvider.forTesting(
      currentUser: UserModel(
        id: 'student-1',
        fullName: 'Student User',
        email: 'student@example.com',
        role: UserRole.student,
        idNumber: 'STU-001',
      ),
    );
  }

  testWidgets('Faculty sees college but not student details', (tester) async {
    final auth = await loginFaculty(tester);
    await pumpProfile(tester, auth);

    expect(tester.getSize(find.byKey(const Key('simple-header'))).height, 72);
    expect(find.text('Account role'), findsOneWidget);
    expect(find.text('ID No.'), findsOneWidget);
    expect(find.text('FAC-001'), findsOneWidget);
    expect(
      find.text('This is the role you selected when you signed in.'),
      findsNothing,
    );
    expect(find.text('College'), findsOneWidget);
    expect(find.text('CITE'), findsOneWidget);
    expect(find.text('Gender'), findsOneWidget);
    expect(find.text('Female'), findsOneWidget);
    expect(find.text('Year Level'), findsNothing);
    expect(find.text('Department'), findsNothing);
    expect(find.text('Block'), findsNothing);
  });

  testWidgets('Student retains year level, college, and block details', (
    tester,
  ) async {
    final auth = await loginStudent(tester);
    auth.currentUser!.college = 'BS Information Technology';
    await pumpProfile(tester, auth);

    expect(find.text('Account role'), findsOneWidget);
    expect(find.text('ID No.'), findsOneWidget);
    expect(find.text('STU-001'), findsOneWidget);
    expect(find.text('Year Level'), findsOneWidget);
    expect(find.text('College'), findsOneWidget);
    expect(find.text('Block'), findsOneWidget);
    expect(find.text('Gender'), findsOneWidget);
    expect(find.text('BSIT'), findsOneWidget);
    expect(find.text('Department'), findsNothing);
  });

  testWidgets('Profile Settings opens and closes without page animation', (
    tester,
  ) async {
    final auth = await loginStudent(tester);
    final navigatorObserver = _TestNavigatorObserver();
    await pumpProfile(tester, auth, navigatorObserver: navigatorObserver);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump();

    expect(find.text('Settings'), findsOneWidget);
    final settingsRoute = navigatorObserver.pushedRoute! as PageRoute<dynamic>;
    expect(settingsRoute.transitionDuration, Duration.zero);
    expect(settingsRoute.reverseTransitionDuration, Duration.zero);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();

    expect(find.text('Profile'), findsOneWidget);
    expect(navigatorObserver.poppedRoute, same(settingsRoute));
  });

  testWidgets('Recent Borrowings shows cancelled requests', (tester) async {
    final auth = await loginStudent(tester);
    final equipment = EquipmentProvider(
      initialEquipment: [
        EquipmentModel(
          id: 'camera-1',
          name: 'Camera',
          category: EquipmentCategory.camera,
          location: 'Media Room',
          status: EquipmentStatus.available,
        ),
      ],
    );
    final requests = RequestProvider(equipment);
    addTearDown(auth.dispose);
    addTearDown(equipment.dispose);
    addTearDown(requests.dispose);

    await requests.submitRequest(
      userId: auth.currentUser!.id,
      borrowerName: auth.currentUser!.fullName,
      equipmentId: 'camera-1',
      equipmentName: 'Camera',
      borrowDate: DateTime.now(),
      returnDate: DateTime.now().add(const Duration(days: 2)),
    );
    final request = requests.requestsForUser(auth.currentUser!.id).single;
    await requests.cancelRequest(request.id);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: equipment),
          ChangeNotifierProvider.value(value: requests),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Recent Borrowings'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Recent Borrowings'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.textContaining('Cancelled on'), findsOneWidget);
  });

  testWidgets('borrowing summary values use their status colors', (
    tester,
  ) async {
    final auth = await loginStudent(tester);
    await pumpProfile(tester, auth);
    await tester.scrollUntilVisible(
      find.text('Total borrowed'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();

    Color summaryValueColor(String label) {
      final card = find
          .ancestor(of: find.text(label), matching: find.byType(Container))
          .first;
      final value = find.descendant(of: card, matching: find.text('0'));
      return tester.widget<Text>(value).style!.color!;
    }

    expect(summaryValueColor('Total borrowed'), AppColors.textPrimary);
    expect(summaryValueColor('Overdue'), AppColors.danger);
    expect(summaryValueColor('Returned'), const Color(0xFF2B6A1E));
    expect(summaryValueColor('Current borrowed'), const Color(0xFFB86200));
  });
}
