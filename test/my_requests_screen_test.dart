import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/models/borrow_request_model.dart';
import 'package:lendy/models/equipment_model.dart';
import 'package:lendy/models/user_model.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/providers/equipment_provider.dart';
import 'package:lendy/providers/request_provider.dart';
import 'package:lendy/screens/my_requests_screen.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Loans tabs follow the request, checkout, and return flow', (
    tester,
  ) async {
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
    await tester.tap(find.byKey(const Key('request-cancel-button')));
    await tester.pumpAndSettle();
    expect(find.text('Cancel request?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-cancel-request')));
    await tester.pumpAndSettle();
    expect(request.status, RequestStatus.cancelled);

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
    await tester.tap(find.text('Approved'));
    await tester.pumpAndSettle();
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
    expect(find.textContaining('Checkout date:'), findsOneWidget);
    expect(find.textContaining('Expected return:'), findsOneWidget);
    expect(find.text('Report Return'), findsOneWidget);
    await tester.tap(find.text('Report Return'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Return Verification Pending'), findsOneWidget);
    expect(find.text('Cancel request'), findsNothing);
    expect(find.text('Report Return'), findsNothing);
    expect(requests.borrowedRequests(user.id), isEmpty);
    expect(requests.returnVerificationRequests(user.id).single.id, request.id);
  });
}
