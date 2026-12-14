import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/models/equipment_model.dart';
import 'package:lendy/models/user_model.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/providers/equipment_provider.dart';
import 'package:lendy/providers/notification_provider.dart';
import 'package:lendy/providers/request_provider.dart';
import 'package:lendy/screens/main_shell.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  late AuthProvider auth;
  late EquipmentProvider equipment;
  late RequestProvider requests;
  late NotificationProvider notifications;

  Future<void> pumpMainShell(
    WidgetTester tester, {
    UserModel? currentUser,
    List<EquipmentModel> initialEquipment = const [],
  }) async {
    auth = AuthProvider.forTesting(currentUser: currentUser);
    equipment = EquipmentProvider(initialEquipment: initialEquipment);
    requests = RequestProvider(equipment);
    notifications = NotificationProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: equipment),
          ChangeNotifierProvider.value(value: requests),
          ChangeNotifierProvider.value(value: notifications),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Loans replaces Request in the bottom navigation', (
    tester,
  ) async {
    const statusBarHeight = 24.0;
    tester.view.padding = FakeViewPadding(
      top: statusBarHeight * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);
    await pumpMainShell(tester);

    expect(find.text('Request'), findsNothing);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('Lendy'), findsOneWidget);
    expect(find.text('Browse Items'), findsNothing);
    expect(find.byKey(const Key('main-scan-button')), findsOneWidget);
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
    expect(find.byKey(const Key('browse-search-scanner')), findsNothing);
    final searchField = find.byKey(const Key('browse-search-field'));
    final searchIcon = find.descendant(
      of: searchField,
      matching: find.byIcon(Icons.search),
    );
    expect(searchIcon, findsOneWidget);
    expect(
      tester.getCenter(searchIcon).dx,
      greaterThan(tester.getRect(searchField).center.dx),
    );
    expect(find.byIcon(Icons.mic_none_outlined), findsNothing);
    final avatarOutline = tester.widget<Container>(
      find.byKey(const Key('dashboard-profile-outline')),
    );
    final avatarDecoration = avatarOutline.decoration! as BoxDecoration;
    expect(avatarDecoration.border!.top.color, const Color(0xFF9FE3A5));
    final header = tester.widget<Container>(
      find.byKey(const Key('dashboard-header')),
    );
    final dashboardHeaderRect = tester.getRect(
      find.byKey(const Key('dashboard-header')),
    );
    expect(dashboardHeaderRect.left, 0);
    expect(
      dashboardHeaderRect.right,
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
    );
    final headerDecoration = header.decoration! as BoxDecoration;
    expect(
      headerDecoration.borderRadius,
      const BorderRadius.only(
        bottomLeft: Radius.circular(48),
        bottomRight: Radius.circular(48),
      ),
    );
    final notificationCircle = tester.widget<Container>(
      find.byKey(const Key('dashboard-notification-circle')),
    );
    final notificationDecoration =
        notificationCircle.decoration! as BoxDecoration;
    expect(notificationDecoration.shape, BoxShape.circle);
    expect(
      tester.getSize(find.byKey(const Key('dashboard-notification-circle'))),
      const Size(36, 36),
    );
    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    final loansHeaderHeight = tester
        .getSize(find.byKey(const Key('loans-header')))
        .height;
    final loansHeaderRect = tester.getRect(
      find.byKey(const Key('loans-header')),
    );
    expect(loansHeaderRect.left, 0);
    expect(
      loansHeaderRect.right,
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
    );
    expect(loansHeaderRect.top, statusBarHeight);
    expect(loansHeaderHeight, lessThan(90));
    final loansHeader = tester.widget<Container>(
      find.byKey(const Key('loans-header')),
    );
    expect((loansHeader.decoration! as BoxDecoration).borderRadius, isNull);
    expect(find.text('Loans'), findsWidgets);
    expect(find.byKey(const Key('loans-header')), findsOneWidget);
    expect(find.byKey(const Key('loans-back')), findsOneWidget);
    expect(find.byKey(const Key('dashboard-profile-avatar')), findsNothing);
    expect(find.byKey(const Key('dashboard-notifications')), findsNothing);
    expect(find.byKey(const Key('main-scan-button')), findsNothing);
    expect(find.text('Messages'), findsNothing);
    expect(find.text('Profile'), findsNothing);
    expect(
      find.text('Track everything you\'ve borrowed, requested, or returned.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('loans-back')));
    await tester.pumpAndSettle();

    expect(find.text('Lendy'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('dashboard-header'))).height,
      greaterThan(loansHeaderHeight),
    );
  });

  testWidgets('tapping Home again resets the Browse filters and search', (
    tester,
  ) async {
    await pumpMainShell(tester);

    equipment
      ..setCategory('Cameras')
      ..setAvailability(EquipmentStatus.borrowed)
      ..setSearchQuery('projector');
    await tester.pumpAndSettle();

    expect(equipment.selectedCategory, 'Cameras');
    expect(equipment.selectedAvailability, EquipmentStatus.borrowed);
    expect(equipment.searchQuery, 'projector');

    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();

    expect(equipment.selectedCategory, isNull);
    expect(equipment.selectedAvailability, isNull);
    expect(equipment.searchQuery, isEmpty);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('browse-search-field')))
          .controller!
          .text,
      isEmpty,
    );
    expect(find.text('All Categories'), findsOneWidget);
    expect(find.text('Any Availability'), findsOneWidget);
  });

  testWidgets('returning to Home resets its scroll position', (tester) async {
    await pumpMainShell(
      tester,
      initialEquipment: List.generate(
        16,
        (index) => EquipmentModel(
          id: 'EQ-$index',
          name: 'Equipment item $index',
          category: EquipmentCategory.accessories,
          location: 'Storage',
          status: EquipmentStatus.available,
        ),
      ),
    );

    final homeScroll = find.descendant(
      of: find.byKey(const Key('browse-scroll-view')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.drag(homeScroll, const Offset(0, -1800));
    await tester.pumpAndSettle();
    var scrollable = tester.state<ScrollableState>(homeScroll);
    expect(scrollable.position.pixels, greaterThan(0));

    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('loans-back')));
    await tester.pumpAndSettle();

    scrollable = tester.state<ScrollableState>(homeScroll);
    expect(scrollable.position.pixels, 0);
  });

  testWidgets('returning to Profile resets its scroll position', (
    tester,
  ) async {
    await pumpMainShell(
      tester,
      currentUser: UserModel(
        id: 'profile-scroll-user',
        fullName: 'Profile Scroll User',
        email: 'profile@example.com',
        role: UserRole.student,
        idNumber: '12345678',
      ),
    );

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    final profileScroll = find.descendant(
      of: find.byKey(const Key('profile-scroll-view')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.drag(profileScroll, const Offset(0, -1200));
    await tester.pumpAndSettle();
    var scrollable = tester.state<ScrollableState>(profileScroll);
    expect(scrollable.position.pixels, greaterThan(0));

    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();

    scrollable = tester.state<ScrollableState>(profileScroll);
    expect(scrollable.position.pixels, 0);
  });

  testWidgets('Loans badges clear when leaving their tab', (tester) async {
    const userId = 'unread-loans-user';
    await pumpMainShell(
      tester,
      currentUser: UserModel(
        id: userId,
        fullName: 'Unread User',
        email: 'unread@example.com',
        role: UserRole.student,
        idNumber: '12345678',
      ),
    );
    await requests.submitRequest(
      userId: userId,
      equipmentId: 'camera-1',
      equipmentName: 'Camera',
      borrowerName: 'Unread User',
      borrowDate: DateTime.now(),
      returnDate: DateTime.now().add(const Duration(days: 2)),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('loans-nav-badge')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loans-tab-badge-pending')), findsOneWidget);
    expect(find.text('NEW'), findsNothing);
    await tester.tap(find.byKey(const Key('loans-tab-chip-borrowed')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('loans-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loans-nav-badge')), findsNothing);

    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    expect(find.text('Cancel request'), findsOneWidget);
    expect(find.byKey(const Key('loans-tab-badge-pending')), findsNothing);
    expect(find.text('NEW'), findsNothing);
  });

  testWidgets('Loan notifications alone do not add a separate nav badge', (
    tester,
  ) async {
    await pumpMainShell(tester);
    notifications.addNotification('Request approved', type: 'approved');
    await tester.pump();

    expect(notifications.unseenLoanUpdateCount, 1);
    expect(find.byKey(const Key('loans-nav-badge')), findsNothing);
  });

  testWidgets('opening Loans does not clear the Notification button badge', (
    tester,
  ) async {
    await pumpMainShell(tester);
    notifications.addNotification('Request approved', type: 'approved');
    await tester.pump();

    expect(
      find.byKey(const Key('dashboard-notification-badge')),
      findsOneWidget,
    );

    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    expect(notifications.unseenLoanUpdateCount, 1);

    await tester.tap(find.byKey(const Key('loans-back')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('dashboard-notification-badge')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('dashboard-notifications')));
    await tester.pumpAndSettle();
    expect(notifications.unseenLoanUpdateCount, 0);
  });

  testWidgets('Loans badge counts unread tab items, not due reminders', (
    tester,
  ) async {
    const userId = 'due-user';
    await pumpMainShell(
      tester,
      currentUser: UserModel(
        id: userId,
        fullName: 'Due User',
        email: 'due@example.com',
        role: UserRole.student,
        idNumber: '12345678',
      ),
    );

    final today = DateUtils.dateOnly(DateTime.now());
    Future<void> addActiveLoan(String equipmentId, DateTime returnDate) async {
      await requests.submitRequest(
        userId: userId,
        equipmentId: equipmentId,
        equipmentName: equipmentId,
        borrowerName: 'Due User',
        borrowDate: today.subtract(const Duration(days: 3)),
        returnDate: returnDate,
      );
      final request = requests
          .requestsForUser(userId)
          .singleWhere((item) => item.equipmentId == equipmentId);
      await requests.checkOut(request.id);
    }

    await addActiveLoan('due-today', today);
    await addActiveLoan('due-soon', today.add(const Duration(days: 2)));
    await addActiveLoan('not-due-soon', today.add(const Duration(days: 5)));
    await tester.pump();

    final badge = find.byKey(const Key('loans-nav-badge'));
    expect(badge, findsOneWidget);
    expect(
      find.descendant(of: badge, matching: find.text('3')),
      findsOneWidget,
    );

    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loans-tab-badge-borrowed')), findsOneWidget);
    expect(find.text('NEW'), findsNothing);
    await tester.tap(find.byKey(const Key('loans-tab-chip-borrowed')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loans-tab-badge-borrowed')), findsOneWidget);
    await tester.tap(find.byKey(const Key('loans-tab-chip-pending')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('loans-back')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('loans-nav-badge')), findsNothing);
    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    expect(find.text('Nothing here yet.'), findsOneWidget);
    expect(find.text('NEW'), findsNothing);
  });

  testWidgets('Messages shows admin reply count and clears it when opened', (
    tester,
  ) async {
    await pumpMainShell(tester);
    notifications.addNotification(
      'Admin replied to your chat.',
      type: 'admin_chat_reply',
    );
    notifications.addNotification('Request approved', type: 'approved');
    await tester.pump();

    expect(find.byKey(const Key('messages-nav-badge')), findsOneWidget);
    expect(find.byKey(const Key('loans-nav-badge')), findsNothing);

    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();

    expect(notifications.unreadAdminChatCount, 0);
    expect(notifications.unseenLoanUpdateCount, 1);

    await tester.tap(find.byKey(const Key('messages-back')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('messages-nav-badge')), findsNothing);
    expect(find.byKey(const Key('loans-nav-badge')), findsNothing);
  });

  testWidgets('chat reply count does not appear on the Notification icon', (
    tester,
  ) async {
    await pumpMainShell(tester);
    notifications.addNotification(
      'Admin replied to your chat.',
      type: 'admin_chat_reply',
    );
    await tester.pump();

    expect(find.byKey(const Key('messages-nav-badge')), findsOneWidget);
    expect(find.byKey(const Key('dashboard-notification-badge')), findsNothing);
  });

  testWidgets('Fabii replies do not appear on the Messages badge', (
    tester,
  ) async {
    await pumpMainShell(tester);
    notifications.addNotification(
      'Fabii replied to your chat.',
      type: 'assistant_reply',
    );
    await tester.pump();

    expect(find.byKey(const Key('messages-nav-badge')), findsNothing);
    expect(find.byKey(const Key('dashboard-notification-badge')), findsNothing);
  });

  testWidgets('system back from Notification returns to Home', (tester) async {
    await pumpMainShell(tester);
    notifications.addNotification('Request approved', type: 'approved');
    notifications.addNotification(
      'Admin replied to your chat.',
      type: 'admin_chat_reply',
    );
    await tester.pump();
    expect(
      find.byKey(const Key('dashboard-notification-badge')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('dashboard-notifications')));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.byKey(const Key('dashboard-profile-avatar')), findsNothing);
    expect(find.byKey(const Key('dashboard-notifications')), findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.text('Admin replied to your chat.'), findsNothing);
    expect(notifications.unreadCount, 2);
    expect(notifications.unseenLoanUpdateCount, 0);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Lendy'), findsOneWidget);
    expect(find.byKey(const Key('dashboard-notification-badge')), findsNothing);
  });

  testWidgets('Notification Page marks only tapped feed items as read', (
    tester,
  ) async {
    await pumpMainShell(tester);
    notifications.addNotification('Request approved', type: 'approved');
    notifications.addNotification(
      'Admin replied to your chat.',
      type: 'admin_chat_reply',
    );
    notifications.addNotification(
      'The Camera was successfully checked out by Test Borrower.',
      type: 'checkout',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('dashboard-notifications')));
    await tester.pumpAndSettle();

    expect(find.text('Request approved'), findsOneWidget);
    expect(find.text('Admin replied to your chat.'), findsNothing);
    expect(
      find.text('The Camera was successfully checked out by Test Borrower.'),
      findsNothing,
    );
    expect(notifications.unreadCount, 3);
    expect(notifications.unreadAdminChatCount, 2);
    expect(notifications.unseenLoanUpdateCount, 0);
    expect(notifications.notificationPageNotifications.single.isSeen, isTrue);
    expect(notifications.notificationPageNotifications.single.isRead, isFalse);

    await tester.tap(find.text('Request approved'));
    await tester.pumpAndSettle();

    expect(notifications.unreadCount, 2);
    expect(notifications.unreadAdminChatCount, 2);
  });

  testWidgets('Notifications back button returns to Home', (tester) async {
    await pumpMainShell(tester);

    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('loans-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dashboard-notifications')));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Lendy'), findsOneWidget);
  });

  testWidgets('Messages opens a full-screen conversation with a back button', (
    tester,
  ) async {
    await pumpMainShell(tester);

    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('messages-back')), findsOneWidget);
    expect(find.text('Lendy Admin'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
    expect(find.byKey(const Key('messages-admin-online')), findsOneWidget);
    expect(find.byKey(const Key('messages-attach-image')), findsOneWidget);
    expect(find.byKey(const Key('dashboard-notifications')), findsNothing);
    expect(find.byKey(const Key('main-scan-button')), findsNothing);
    expect(find.text('Scan'), findsNothing);
    expect(find.text('Home'), findsNothing);

    tester.view.devicePixelRatio = 1;
    for (final width in [390.0, 768.0, 1024.0]) {
      tester.view.physicalSize = Size(width, 720);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('messages-composer'))).width,
        closeTo(width < 980 ? width : 980, 0.1),
        reason: 'message composer should fit a $width px viewport',
      );
    }

    await tester.tap(find.byKey(const Key('messages-back')));
    await tester.pumpAndSettle();

    expect(find.text('Lendy'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
  });

  testWidgets('system back from Messages returns to Home', (tester) async {
    await pumpMainShell(tester);

    await tester.tap(find.text('Loans').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('loans-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Lendy'), findsOneWidget);
  });

  testWidgets('system back on Home shows exit prompt', (tester) async {
    await pumpMainShell(tester);

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(find.text('Tap again to exit'), findsOneWidget);
  });

  testWidgets('second system back on Home exits the app', (tester) async {
    await pumpMainShell(tester);
    var exited = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemNavigator.pop') exited = true;
          return null;
        });

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(exited, isTrue);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });
}
