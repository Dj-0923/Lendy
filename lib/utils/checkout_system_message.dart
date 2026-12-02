import 'package:flutter/painting.dart';

TextSpan? checkoutMessageSpan(String text) {
  final match = RegExp(
    r'^The (.+) was successfully checked out by (.+) on (.+)\.$',
  ).firstMatch(text);
  if (match == null) return null;

  TextSpan emphasized(String? value) => TextSpan(
    text: value,
    style: const TextStyle(fontWeight: FontWeight.bold),
  );

  return TextSpan(
    children: [
      const TextSpan(text: 'The '),
      emphasized(match.group(1)),
      const TextSpan(text: ' was successfully checked out by '),
      emphasized(match.group(2)),
      const TextSpan(text: ' on '),
      emphasized(match.group(3)),
      const TextSpan(text: '.'),
    ],
  );
}

String buildCheckoutSystemMessage({
  required String itemName,
  required String borrowerName,
  required DateTime checkedOutAt,
}) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final date = checkedOutAt.toUtc().add(const Duration(hours: 8));
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'AM' : 'PM';
  final item = itemName.trim().isEmpty ? 'requested item' : itemName.trim();
  final borrower = borrowerName.trim().isEmpty
      ? 'Borrower'
      : borrowerName.trim();

  return 'The $item was successfully checked out by $borrower on '
      '${months[date.month - 1]} ${date.day}, ${date.year} at '
      '$hour:$minute $period.';
}
