import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../models/equipment_model.dart';
import '../providers/auth_provider.dart';

class BorrowerAssistantApiException implements Exception {
  const BorrowerAssistantApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BorrowerAssistantItem {
  const BorrowerAssistantItem({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    required this.tag,
    required this.statusLabel,
    required this.status,
    this.dueDate = '',
  });

  factory BorrowerAssistantItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final statusLabel = json['status'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.isEmpty ||
        statusLabel is! String) {
      throw const FormatException('The assistant returned an invalid item.');
    }
    final status = switch (statusLabel) {
      'Borrowed' => EquipmentStatus.borrowed,
      'Reserved' => EquipmentStatus.reserved,
      'Return Pending' => EquipmentStatus.reserved,
      'In Maintenance' => EquipmentStatus.maintenance,
      'Available' => EquipmentStatus.available,
      _ => throw const FormatException(
        'The assistant returned an invalid item status.',
      ),
    };
    return BorrowerAssistantItem(
      id: id,
      name: name,
      category: json['category'] is String ? json['category'] as String : '',
      location: json['location'] is String ? json['location'] as String : '',
      tag: json['tag'] is String ? json['tag'] as String : '',
      statusLabel: statusLabel,
      status: status,
      dueDate: json['dueDate'] is String ? json['dueDate'] as String : '',
    );
  }

  final String id;
  final String name;
  final String category;
  final String location;
  final String tag;
  final String statusLabel;
  final EquipmentStatus status;

  /// Return date (`yyyy-MM-dd`) when the assistant lists the user's own loans,
  /// such as "due soon" items. Empty for ordinary inventory items.
  final String dueDate;

  EquipmentModel toEquipmentModel({EquipmentModel? inventoryItem}) {
    final parsedItem = EquipmentModel.fromFirestore(
      documentId: id,
      data: {
        'name': name,
        'category': category,
        'location': location,
        'tag': tag,
      },
      status: status,
    );
    return EquipmentModel(
      id: id,
      name: name,
      category: inventoryItem?.category ?? parsedItem.category,
      categoryName: category.isNotEmpty
          ? category
          : inventoryItem?.categoryName,
      assetTag: tag.isNotEmpty ? tag : inventoryItem?.assetTag,
      brand: inventoryItem?.brand,
      details: inventoryItem?.details,
      location: location.isNotEmpty ? location : inventoryItem?.location ?? '',
      image: inventoryItem?.image,
      status: status,
    );
  }
}

/// A tappable follow-up the assistant offers, e.g. "Wanna borrow an item
/// today?". Tapping it sends [question] back to the assistant.
class BorrowerAssistantChoice {
  const BorrowerAssistantChoice({required this.label, required this.question});

  factory BorrowerAssistantChoice.fromJson(Map<String, dynamic> json) {
    final label = json['label'];
    final question = json['question'];
    if (label is! String ||
        label.trim().isEmpty ||
        question is! String ||
        question.trim().isEmpty) {
      throw const FormatException('The assistant returned an invalid choice.');
    }
    return BorrowerAssistantChoice(label: label, question: question);
  }

  final String label;
  final String question;

  Map<String, dynamic> toJson() => {'label': label, 'question': question};
}

List<BorrowerAssistantChoice> parseBorrowerAssistantChoices(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) {
    throw const FormatException('The assistant returned invalid choices.');
  }
  final choices = <BorrowerAssistantChoice>[];
  for (final rawChoice in raw) {
    if (rawChoice is! Map<String, dynamic>) {
      throw const FormatException('The assistant returned an invalid choice.');
    }
    choices.add(BorrowerAssistantChoice.fromJson(rawChoice));
  }
  return choices;
}

class BorrowerAssistantReply {
  const BorrowerAssistantReply({
    required this.answer,
    required this.items,
    this.choices = const [],
  });

  final String answer;
  final List<BorrowerAssistantItem> items;
  final List<BorrowerAssistantChoice> choices;
}

class BorrowerAssistantService {
  BorrowerAssistantService({
    http.Client? client,
    Future<String?> Function()? getIdToken,
    this.apiUrl = approvalApiUrl,
  }) : _client = client,
       _getIdToken = getIdToken;

  final http.Client? _client;
  final Future<String?> Function()? _getIdToken;
  final String apiUrl;

  Future<BorrowerAssistantReply> ask(String question) async {
    final token = _getIdToken == null
        ? await FirebaseAuth.instance.currentUser?.getIdToken()
        : await _getIdToken();
    if (token == null || token.isEmpty) {
      throw const BorrowerAssistantApiException(
        'Please sign in again to use the assistant.',
      );
    }

    final client = _client ?? http.Client();
    late final http.Response response;
    try {
      response = await client
          .post(
            Uri.parse('$apiUrl/borrower-assistant'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'question': question}),
          )
          .timeout(const Duration(seconds: 55));
    } on TimeoutException {
      rethrow;
    } on http.ClientException {
      rethrow;
    } finally {
      if (_client == null) client.close();
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'The assistant returned an invalid response.',
      );
    }
    if (response.statusCode != 200) {
      final message = decoded['error'];
      throw BorrowerAssistantApiException(
        message is String ? message : 'Could not get an assistant response.',
      );
    }
    final answer = decoded['answer'];
    if (answer is! String || answer.trim().isEmpty) {
      throw const FormatException('The assistant returned an invalid answer.');
    }
    final rawItems = decoded['items'];
    if (rawItems is! List) {
      throw const FormatException('The assistant returned invalid item data.');
    }
    final items = <BorrowerAssistantItem>[];
    for (final rawItem in rawItems) {
      if (rawItem is! Map<String, dynamic>) {
        throw const FormatException('The assistant returned an invalid item.');
      }
      items.add(BorrowerAssistantItem.fromJson(rawItem));
    }
    return BorrowerAssistantReply(
      answer: answer,
      items: items,
      choices: parseBorrowerAssistantChoices(decoded['choices']),
    );
  }
}
