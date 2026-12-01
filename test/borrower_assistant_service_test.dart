import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lendy/models/equipment_model.dart';
import 'package:lendy/services/borrower_assistant_service.dart';
import 'package:lendy/utils/borrower_assistant_conversation_store.dart';

void main() {
  test('assistant maps approved inventory to the Reserved equipment status', () {
    final item = BorrowerAssistantItem.fromJson({
      'id': 'equipment-1',
      'name': 'Projector',
      'status': 'Reserved',
    });

    expect(item.status, EquipmentStatus.reserved);
    expect(item.statusLabel, 'Reserved');
  });

  test('assistant items keep the due date of the user\'s own loans', () {
    final item = BorrowerAssistantItem.fromJson({
      'id': 'equipment-1',
      'name': 'Canon R50',
      'status': 'Borrowed',
      'dueDate': '2026-12-03',
    });

    expect(item.dueDate, '2026-12-03');
    expect(
      BorrowerAssistantItem.fromJson({
        'id': 'equipment-2',
        'name': 'Projector',
        'status': 'Available',
      }).dueDate,
      isEmpty,
    );
  });

  test('assistant replies parse tappable choices and tolerate none', () async {
    BorrowerAssistantService serviceReplying(Map<String, dynamic> body) {
      return BorrowerAssistantService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(body),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
        getIdToken: () async => 'token',
        apiUrl: 'https://example.test',
      );
    }

    final withChoices = await serviceReplying({
      'answer': 'To give you the right answer, what would you like to do?',
      'items': [],
      'choices': [
        {
          'label': 'Wanna borrow an item today?',
          'question': 'Wanna borrow an item today?',
        },
        {
          'label': 'Wanna see the borrowed item today?',
          'question': 'Wanna see the borrowed item today?',
        },
      ],
    }).ask('borrowed items today');
    expect(withChoices.choices.map((choice) => choice.label), [
      'Wanna borrow an item today?',
      'Wanna see the borrowed item today?',
    ]);

    final withoutChoices = await serviceReplying({
      'answer': 'Ok',
      'items': [],
    }).ask('hello');
    expect(withoutChoices.choices, isEmpty);

    expect(
      () => serviceReplying({
        'answer': 'Ok',
        'items': [],
        'choices': [
          {'label': 'Missing question'},
        ],
      }).ask('hello'),
      throwsA(isA<FormatException>()),
    );
  });

  test('conversation store round-trips choices and item due dates', () {
    const message = BorrowerAssistantConversationMessage(
      text: 'You have 1 item due soon.',
      fromUser: false,
      items: [
        BorrowerAssistantItem(
          id: 'equipment-1',
          name: 'Canon R50',
          category: 'Camera',
          location: 'Room 1',
          tag: 'CAM-001',
          statusLabel: 'Borrowed',
          status: EquipmentStatus.borrowed,
          dueDate: '2026-12-03',
        ),
      ],
      choices: [
        BorrowerAssistantChoice(
          label: 'Show my due soon items',
          question: 'Show my due soon items',
        ),
      ],
    );

    final restored = BorrowerAssistantConversationMessage.fromJson(
      jsonDecode(jsonEncode(message.toJson())) as Map<String, dynamic>,
    );

    expect(restored.items.single.dueDate, '2026-12-03');
    expect(restored.choices.single.question, 'Show my due soon items');
  });
}
