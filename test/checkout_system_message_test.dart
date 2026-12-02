import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/utils/checkout_system_message.dart';

void main() {
  test('emphasizes item, borrower, and checkout date in the chat message', () {
    final span = checkoutMessageSpan(
      'The Camera was successfully checked out by Alex Cruz on '
      'December 2, 2026 at 10:05 AM.',
    );

    expect(span, isNotNull);
    final children = span!.children!;
    final itemName = children[1] as TextSpan;
    final borrowerName = children[3] as TextSpan;
    final checkoutDate = children[5] as TextSpan;
    expect(itemName.text, 'Camera');
    expect(itemName.style?.fontWeight, FontWeight.bold);
    expect(borrowerName.text, 'Alex Cruz');
    expect(borrowerName.style?.fontWeight, FontWeight.bold);
    expect(checkoutDate.text, 'December 2, 2026 at 10:05 AM');
    expect(checkoutDate.style?.fontWeight, FontWeight.bold);
  });

  test('does not parse other system messages as checkout events', () {
    expect(checkoutMessageSpan('Your request was approved.'), isNull);
  });

  test('formats checkout messages using Manila date and time', () {
    final message = buildCheckoutSystemMessage(
      itemName: 'Camera',
      borrowerName: 'Alex Cruz',
      checkedOutAt: DateTime.utc(2026, 12, 2, 2, 5),
    );

    expect(
      message,
      'The Camera was successfully checked out by Alex Cruz on '
      'December 2, 2026 at 10:05 AM.',
    );
  });

  test('formats midnight and falls back for empty names', () {
    final message = buildCheckoutSystemMessage(
      itemName: ' ',
      borrowerName: '',
      checkedOutAt: DateTime.utc(2026, 12, 1, 16),
    );

    expect(
      message,
      'The requested item was successfully checked out by Borrower on '
      'December 2, 2026 at 12:00 AM.',
    );
  });
}
