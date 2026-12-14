import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/models/borrow_request_model.dart';
import 'package:lendy/models/equipment_model.dart';
import 'package:lendy/models/user_model.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/providers/equipment_provider.dart';
import 'package:lendy/providers/request_provider.dart';
import 'package:lendy/screens/my_requests_screen.dart';
import 'package:lendy/theme/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('loan updates retain highlights without showing the NEW badge', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final user = UserModel(
      id: 'unread-borrower',
      fullName: 'Test Borrower',
      email: 'borrower@example.com',
      role: UserRole.student,
      idNumber: '12345',
    );
    final auth = AuthProvider.forTesting(currentUser: user);
    final equipment = EquipmentProvider(
      initialEquipment: [
        EquipmentModel(
          id: 'camera-1',
          name: 'Camera',
          category: EquipmentCategory.camera,
          location: 'Media Room',
          status: EquipmentStatus.available,
        ),
        EquipmentModel(
          id: 'projector-1',
          name: 'Projector',
          category: EquipmentCategory.projector,
          location: 'AV Room',
          status: EquipmentStatus.available,
        ),
      ],
    );
    final requests = RequestProvider(equipment);
    addTearDown(auth.dispose);
    addTearDown(equipment.dispose);
    addTearDown(requests.dispose);

    Future<void> submit(String equipmentId, String equipmentName) =>
        requests.submitRequest(
          userId: user.id,
          equipmentId: equipmentId,
          equipmentName: equipmentName,
          borrowerName: user.fullName,
          borrowDate: DateTime.now(),
          returnDate: DateTime.now().add(const Duration(days: 2)),
        );

    await submit('camera-1', 'Camera');
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: equipment),
          ChangeNotifierProvider.value(value: requests),
        ],
        child: MaterialApp(home: MyRequestsScreen(onBackTap: () {})),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loans-tab-badge-pending')), findsOneWidget);
    expect(find.text('NEW'), findsNothing);
    expect(
      find.byWidgetPredicate((widget) {
        if (widget is! Container) return false;
        final decoration = widget.decoration;
        return decoration is BoxDecoration &&
            decoration.color == const Color(0xFFE6F3F1);
      }),
      findsOneWidget,
    );

    await submit('projector-1', 'Projector');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('loans-tab-badge-pending')))
          .data,
      '2',
    );
    expect(find.text('NEW'), findsNothing);

    final chipRect = tester.getRect(
      find.byKey(const Key('loans-tab-chip-pending')),
    );
    final badgeRect = tester.getRect(
      find.byKey(const Key('loans-tab-badge-container-pending')),
    );
    expect(badgeRect.right, closeTo(chipRect.right, 1));
    expect(badgeRect.center.dy, closeTo(chipRect.top, 1));

    await tester.tap(find.byKey(const Key('loans-tab-chip-approved')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('loans-tab-chip-pending')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loans-tab-badge-pending')), findsNothing);
    expect(find.text('NEW'), findsNothing);
  });

  testWidgets('Loans tabs follow the request, checkout, and return flow', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final user = UserModel(
      id: 'borrower-1',
      fullName: 'Test Borrower',
      email: 'borrower@example.com',
      role: UserRole.student,
      idNumber: '12345',
    );
    final auth = AuthProvider.forTesting(currentUser: user);
    final equipment = EquipmentProvider(
      initialEquipment: [
        EquipmentModel(
          id: 'equipment-1',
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
      userId: user.id,
      equipmentId: 'equipment-1',
      equipmentName: 'Camera',
      borrowerName: user.fullName,
      borrowDate: DateTime.now(),
      returnDate: DateTime.now().add(const Duration(days: 2)),
    );
    var request = requests.requestsForUser(user.id).single;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: equipment),
          ChangeNotifierProvider.value(value: requests),
        ],
        child: MaterialApp(home: MyRequestsScreen(onBackTap: () {})),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pending'), findsNWidgets(2));
    for (final tab in ['Approved', 'Borrowed', 'History']) {
      expect(find.text(tab), findsOneWidget);
    }
    expect(find.text('Camera'), findsOneWidget);
    expect(find.textContaining('Request date:'), findsOneWidget);
    expect(find.text('Cancel request'), findsOneWidget);
    final cancelButton = tester.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const Key('request-cancel-button')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(cancelButton.style!.backgroundColor!.resolve({}), AppColors.danger);
    expect(find.byKey(const Key('loans-tab-badge-pending')), findsOneWidget);
    expect(find.text('NEW'), findsNothing);
    await tester.tap(find.byKey(const Key('request-cancel-button')));
    await tester.pumpAndSettle();
    expect(find.text('Cancel request?'), findsOneWidget);
    expect(find.byKey(const Key('cancel-request-dialog')), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Keep request'), findsOneWidget);
    expect(find.byType(FilledButton), findsNWidgets(2));
    expect(find.byKey(const Key('confirm-cancel-request')), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-cancel-request')));
    await tester.pumpAndSettle();
    expect(request.status, RequestStatus.cancelled);
    expect(find.text('Request cancelled.'), findsOneWidget);
    expect(find.byKey(const Key('loans-tab-badge-history')), findsOneWidget);

    await requests.submitRequest(
      userId: user.id,
      equipmentId: 'equipment-1',
      equipmentName: 'Camera',
      borrowerName: user.fullName,
      borrowDate: DateTime.now(),
      returnDate: DateTime.now().add(const Duration(days: 2)),
    );
    request = requests.requestsForUser(user.id).last;

    request.status = RequestStatus.approved;
    await tester.pump();
    expect(find.byKey(const Key('loans-tab-badge-approved')), findsOneWidget);
    await tester.tap(find.text('Approved'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loans-tab-badge-approved')), findsOneWidget);
    expect(find.text('NEW'), findsNothing);
    expect(find.text('Check Out'), findsOneWidget);
    await tester.tap(find.text('Check Out'));
    await tester.pumpAndSettle();
    expect(find.text('Scan the approved item to check out'), findsOneWidget);
    expect(request.status, RequestStatus.approved);
    await tester.tap(find.byKey(const Key('qr-scan-back')));
    await tester.pumpAndSettle();

    await requests.checkOut(request.id);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Borrowed'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loans-tab-badge-borrowed')), findsOneWidget);
    expect(find.textContaining('Checkout date:'), findsOneWidget);
    expect(find.textContaining('Expected return:'), findsOneWidget);
    expect(find.text('Report Return'), findsOneWidget);
    await tester.tap(find.text('Report Return'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('loans-tab-badge-pending')), findsOneWidget);
    expect(find.text('NEW'), findsNothing);
    expect(find.textContaining('Return Verification Pending'), findsOneWidget);
    expect(
      find.text('Your return is waiting for admin verification.'),
      findsNothing,
    );
    expect(find.byKey(const Key('loan-policy-reminder')), findsNothing);
    expect(find.text('Cancel request'), findsNothing);
    expect(find.text('Report Return'), findsNothing);
    expect(requests.borrowedRequests(user.id), isEmpty);
    expect(requests.returnVerificationRequests(user.id).single.id, request.id);
  });
}
