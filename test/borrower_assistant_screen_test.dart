import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/providers/equipment_provider.dart';
import 'package:lendy/providers/request_provider.dart';
import 'package:lendy/models/equipment_model.dart';
import 'package:lendy/models/user_model.dart';
import 'package:lendy/screens/borrower_assistant_screen.dart';
import 'package:lendy/screens/browse_screen.dart';
import 'package:lendy/services/borrower_assistant_service.dart';
import 'package:lendy/theme/app_colors.dart';
import 'package:lendy/utils/borrower_assistant_conversation_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpMaintenanceAssistant(
  WidgetTester tester,
  List<EquipmentModel> equipment,
) async {
  final client = MockClient(
    (_) async =>
        throw StateError('Maintenance questions should use inventory.'),
  );
  addTearDown(client.close);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider.forTesting()),
        ChangeNotifierProvider(
          create: (_) => EquipmentProvider(initialEquipment: equipment),
        ),
      ],
      child: MaterialApp(
        home: BorrowerAssistantScreen(
          service: BorrowerAssistantService(
            client: client,
            getIdToken: () async => 'test-token',
            apiUrl: 'https://example.test',
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('assistant composer fits phone, tablet, and wide screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider.forTesting()),
          ChangeNotifierProvider(create: (_) => EquipmentProvider()),
        ],
        child: const MaterialApp(home: BorrowerAssistantScreen()),
      ),
    );

    for (final width in [390.0, 768.0, 1024.0]) {
      tester.view.physicalSize = Size(width, 720);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('assistant-composer'))).width,
        closeTo(width < 980 ? width : 980, 0.1),
        reason: 'assistant composer should fit a $width px viewport',
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'saves a reply after leaving the assistant and shows a Browse notice',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      BorrowerAssistantConversationStore.replyNotice.value = null;
      final responseCompleter = Completer<http.Response>();
      var requestStarted = false;
      final client = MockClient((_) {
        requestStarted = true;
        return responseCompleter.future;
      });
      addTearDown(client.close);
      const userId = 'assistant-reply-test-user';

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => AuthProvider.forTesting(
                currentUser: UserModel(
                  id: userId,
                  fullName: 'Test Borrower',
                  email: 'borrower@example.test',
                  role: UserRole.student,
                  idNumber: 'TEST-001',
                  mustChangePassword: false,
                ),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => EquipmentProvider(initialEquipment: const []),
            ),
          ],
          child: MaterialApp(
            home: BrowseScreen(
              assistantService: BorrowerAssistantService(
                client: client,
                getIdToken: () async => 'test-token',
                apiUrl: 'https://example.test',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('browse-ai-assistant-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'What items are available?',
      );
      await tester.tap(find.byKey(const Key('borrower-assistant-send')));
      await tester.pump();
      expect(requestStarted, isTrue);

      Navigator.of(tester.element(find.byType(BorrowerAssistantScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        BorrowerAssistantConversationStore.replyNotice.value?.state,
        BorrowerAssistantNoticeState.replying,
      );

      await tester.tap(find.byKey(const Key('browse-ai-assistant-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        BorrowerAssistantConversationStore.replyNotice.value?.state,
        BorrowerAssistantNoticeState.replying,
      );
      expect(find.bySemanticsLabel('Assistant is typing'), findsOneWidget);
      Navigator.of(tester.element(find.byType(BorrowerAssistantScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      responseCompleter.complete(
        http.Response(
          jsonEncode({'answer': 'The projector is available.', 'items': []}),
          200,
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      final replyBadge = find.byKey(const Key('browse-ai-reply-badge'));
      expect(replyBadge, findsOneWidget);
      expect(
        find.descendant(of: replyBadge, matching: find.text('1')),
        findsOneWidget,
      );
      final savedConversation = await BorrowerAssistantConversationStore.load(
        userId,
      );
      final assistantRect = tester.getRect(
        find.byKey(const Key('browse-ai-assistant-button')),
      );
      expect(assistantRect.right, greaterThan(0));
      await tester.tap(find.byKey(const Key('browse-ai-assistant-button')));
      await tester.pumpAndSettle();

      expect(find.text('What items are available?'), findsOneWidget);
      expect(find.text('The projector is available.'), findsOneWidget);
      expect(find.bySemanticsLabel('Assistant is typing'), findsNothing);
      expect(BorrowerAssistantConversationStore.replyNotice.value, isNull);
      expect(replyBadge, findsNothing);
      expect(
        savedConversation?.messages.map((message) => message.text),
        contains('The projector is available.'),
      );
      Navigator.of(tester.element(find.byType(BorrowerAssistantScreen))).pop();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('keeps typing after reopening until the pending reply arrives', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    BorrowerAssistantConversationStore.replyNotice.value = null;
    final responseCompleter = Completer<http.Response>();
    final client = MockClient((_) => responseCompleter.future);
    addTearDown(client.close);
    const userId = 'assistant-pending-reply-user';

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => AuthProvider.forTesting(
              currentUser: UserModel(
                id: userId,
                fullName: 'Test Borrower',
                email: 'borrower@example.test',
                role: UserRole.student,
                idNumber: 'TEST-001',
                mustChangePassword: false,
              ),
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => EquipmentProvider(initialEquipment: const []),
          ),
        ],
        child: MaterialApp(
          home: BrowseScreen(
            assistantService: BorrowerAssistantService(
              client: client,
              getIdToken: () async => 'test-token',
              apiUrl: 'https://example.test',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('browse-ai-assistant-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'What items are available?',
    );
    await tester.tap(find.byKey(const Key('borrower-assistant-send')));
    await tester.pump();
    expect(find.bySemanticsLabel('Assistant is typing'), findsOneWidget);

    Navigator.of(tester.element(find.byType(BorrowerAssistantScreen))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('browse-ai-assistant-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.bySemanticsLabel('Assistant is typing'), findsOneWidget);
    responseCompleter.complete(
      http.Response(
        jsonEncode({'answer': 'The projector is available.', 'items': []}),
        200,
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();

    expect(find.text('The projector is available.'), findsOneWidget);
    expect(find.bySemanticsLabel('Assistant is typing'), findsNothing);
    expect(BorrowerAssistantConversationStore.replyNotice.value, isNull);
  });

  testWidgets('maintenance question shows only maintenance items', (
    tester,
  ) async {
    final equipment = [
      EquipmentModel.fromFirestore(
        documentId: 'maintenance-monitor',
        data: {
          'name': 'Maintenance Monitor',
          'category': 'Computers',
          'location': 'Technical Room',
        },
        status: EquipmentStatus.maintenance,
      ),
      EquipmentModel.fromFirestore(
        documentId: 'available-camera',
        data: {
          'name': 'Available Camera',
          'category': 'Cameras',
          'location': 'Storage Room',
        },
        status: EquipmentStatus.available,
      ),
    ];
    await pumpMaintenanceAssistant(tester, equipment);

    await tester.enterText(find.byType(TextField), 'maintenance items?');
    await tester.tap(find.byKey(const Key('borrower-assistant-send')));
    await tester.pumpAndSettle();

    expect(
      find.text('1 item(s) are currently in maintenance.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('assistant-landscape-item-maintenance-monitor')),
      findsOneWidget,
    );
    expect(find.text('Available Camera'), findsNothing);
  });

  testWidgets('maintenance question says when the inventory has no matches', (
    tester,
  ) async {
    final equipment = [
      EquipmentModel.fromFirestore(
        documentId: 'available-camera',
        data: {
          'name': 'Available Camera',
          'category': 'Cameras',
          'location': 'Storage Room',
        },
        status: EquipmentStatus.available,
      ),
    ];
    await pumpMaintenanceAssistant(tester, equipment);

    await tester.enterText(find.byType(TextField), 'maintenance items?');
    await tester.tap(find.byKey(const Key('borrower-assistant-send')));
    await tester.pumpAndSettle();

    expect(
      find.text('There are no items in maintenance right now.'),
      findsOneWidget,
    );
    expect(find.text('Available Camera'), findsNothing);
  });

  testWidgets(
    'shows typing while waiting and lets borrowers request a suggested item',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final responseCompleter = Completer<http.Response>();
      var requestCount = 0;
      final client = MockClient((request) async {
        expect(request.url.path, '/borrower-assistant');
        expect(request.headers['Authorization'], 'Bearer test-token');
        requestCount++;
        expect(jsonDecode(request.body), {
          'question': 'What items are available?',
        });
        return responseCompleter.future;
      });
      addTearDown(client.close);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider.forTesting()),
            ChangeNotifierProvider(
              create: (_) => EquipmentProvider(
                initialEquipment: [
                  EquipmentModel.fromFirestore(
                    documentId: 'projector-1',
                    data: {
                      'name': 'Projector',
                      'category': 'Projectors',
                      'location': 'AV Room',
                      'tag': 'PRJ-001',
                      'brand': 'Epson',
                      'details': 'HD projector with HDMI input.',
                    },
                    status: EquipmentStatus.available,
                  ),
                ],
              ),
            ),
            ChangeNotifierProxyProvider<EquipmentProvider, RequestProvider>(
              create: (context) =>
                  RequestProvider(context.read<EquipmentProvider>()),
              update: (context, equipment, requests) =>
                  requests ?? RequestProvider(equipment),
            ),
          ],
          child: MaterialApp(
            home: BorrowerAssistantScreen(
              service: BorrowerAssistantService(
                client: client,
                getIdToken: () async => 'test-token',
                apiUrl: 'https://example.test',
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final assistantAvatar = tester.widget<CircleAvatar>(
        find.byKey(const Key('assistant-profile-avatar')),
      );
      expect(assistantAvatar.backgroundImage, isNull);
      final assistantImage = tester.widget<Image>(
        find.descendant(
          of: find.byKey(const Key('assistant-profile-avatar')),
          matching: find.byType(Image),
        ),
      );
      expect(
        assistantImage.image,
        const AssetImage('assets/images/fabi_pfp.png'),
      );
      expect(assistantImage.width, 38);
      expect(assistantImage.height, 38);
      expect(assistantImage.filterQuality, FilterQuality.high);
      expect(
        find.byKey(const Key('assistant-suggestions-list')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('assistant-suggestions-list')),
          matching: find.byType(ActionChip),
        ),
        findsWidgets,
      );
      await tester.enterText(
        find.byType(TextField),
        'What items are available?',
      );
      await tester.tap(find.byKey(const Key('borrower-assistant-send')));
      await tester.pump();

      expect(find.bySemanticsLabel('Assistant is typing'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      responseCompleter.complete(
        http.Response(
          jsonEncode({
            'answer':
                'One projector is available. Choose one below to request it.',
            'items': [
              {
                'id': 'projector-1',
                'name': 'Projector',
                'category': 'Projectors',
                'location': 'AV Room',
                'tag': 'PRJ-001',
                'status': 'Available',
              },
            ],
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();

      final conversation = find.byType(ListView).first;
      await tester.drag(conversation, const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(find.text('What items are available?'), findsOneWidget);
      await tester.drag(conversation, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'One projector is available. Choose one below to request it.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('assistant-suggestions-list')), findsNothing);
      expect(find.text('Projector'), findsOneWidget);
      expect(find.text('PROJECTORS'), findsOneWidget);
      expect(find.text('PRJ-001'), findsOneWidget);
      expect(find.text('AV Room'), findsOneWidget);
      final locationIcon = tester.widget<Icon>(find.byIcon(Icons.location_on));
      expect(locationIcon.color, AppColors.primaryLight);
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('assistant-landscape-item-projector-1')),
        findsOneWidget,
      );
      final requestButton = find.byKey(
        const Key('assistant-request-item-projector-1'),
      );
      expect(requestButton, findsOneWidget);
      final detailsButton = find.byKey(
        const Key('assistant-view-details-item-projector-1'),
      );
      expect(detailsButton, findsOneWidget);

      await tester.tap(detailsButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('equipment-details-dialog')), findsOneWidget);
      expect(find.text('Brand: Epson'), findsOneWidget);
      expect(find.text('HD projector with HDMI input.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('equipment-details-close')));
      await tester.pumpAndSettle();

      await tester.tap(requestButton);
      await tester.pumpAndSettle();
      expect(find.text('Request Equipment'), findsOneWidget);
      expect(find.text('Projector'), findsOneWidget);

      Navigator.of(tester.element(find.text('Request Equipment'))).pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('assistant-suggestions-list')), findsNothing);
      expect(
        find.byKey(const Key('assistant-suggestion-Available items?')),
        findsNothing,
      );
      expect(requestCount, 1);
    },
  );

  testWidgets('selecting a suggested question hides the recommendations', (
    tester,
  ) async {
    String? submittedQuestion;
    final client = MockClient((request) async {
      submittedQuestion =
          (jsonDecode(request.body) as Map<String, dynamic>)['question']
              as String?;
      return http.Response(
        jsonEncode({'answer': 'Oo, may camera.', 'items': []}),
        200,
      );
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider.forTesting()),
          ChangeNotifierProvider(create: (_) => EquipmentProvider()),
          ChangeNotifierProxyProvider<EquipmentProvider, RequestProvider>(
            create: (context) =>
                RequestProvider(context.read<EquipmentProvider>()),
            update: (context, equipment, requests) =>
                requests ?? RequestProvider(equipment),
          ),
        ],
        child: MaterialApp(
          home: BorrowerAssistantScreen(
            service: BorrowerAssistantService(
              client: client,
              getIdToken: () async => 'test-token',
              apiUrl: 'https://example.test',
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('assistant-suggestions-list')), findsOneWidget);
    final suggestionFinder = find.descendant(
      of: find.byKey(const Key('assistant-suggestions-list')),
      matching: find.byType(ActionChip),
    );
    final selectedChip = tester.widget<ActionChip>(suggestionFinder.first);
    final selectedQuestion = (selectedChip.label as Text).data!;
    await tester.tap(suggestionFinder.first);
    await tester.pumpAndSettle();

    expect(submittedQuestion, selectedQuestion);
    expect(find.text(selectedQuestion), findsOneWidget);
    expect(find.text('Oo, may camera.'), findsOneWidget);
    expect(find.byKey(const Key('assistant-suggestions-list')), findsNothing);
  });

  testWidgets('suggested questions rotate each time the assistant opens', (
    tester,
  ) async {
    const tagalogQuestions = {
      'Anong equipment ang available?',
      'May camera ba na pwedeng hiramin?',
      'Paano mag-request ng equipment?',
      'Kailan ang due date ng loan ko?',
      'Saan ko makikita ang Pending requests?',
      'Ano ang status ng loan ko?',
      'Paano mag-check out ng approved item?',
      'Paano gumagana ang return verification?',
      'Saan ko makikita ang Loans History?',
      'Saan ko makikita ang profile ko?',
      'Paano baguhin ang notification settings?',
      'Ano ang mga hiniram ko?',
    };
    const englishQuestions = {
      'What equipment is available?',
      'Can I borrow a camera?',
      'How can I borrow equipment?',
      'When is my loan due?',
      'Where do I find Pending requests?',
      'What are my active loans?',
      'How do I check out an approved item?',
      'How does return verification work?',
      'Where do I find Loan History?',
      'Where can I find my profile?',
      'How do I change notification settings?',
      'What items have I borrowed?',
    };
    const supportedQuestions = {...tagalogQuestions, ...englishQuestions};

    var openCount = 0;
    Widget buildAssistant() => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider.forTesting()),
        ChangeNotifierProvider(create: (_) => EquipmentProvider()),
      ],
      child: MaterialApp(
        home: BorrowerAssistantScreen(key: ValueKey(openCount++)),
      ),
    );

    Set<String> visibleQuestions() => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('assistant-suggestions-list')),
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data!)
        .toSet();

    await tester.pumpWidget(buildAssistant());
    await tester.pumpAndSettle();
    final firstVisit = visibleQuestions();
    expect(firstVisit, hasLength(6));
    expect(supportedQuestions.containsAll(firstVisit), isTrue);
    expect(firstVisit.any(tagalogQuestions.contains), isTrue);
    expect(firstVisit.any(englishQuestions.contains), isTrue);
    final firstTagalogCount = firstVisit
        .where(tagalogQuestions.contains)
        .length;

    await tester.pumpWidget(buildAssistant());
    await tester.pumpAndSettle();
    final secondVisit = visibleQuestions();
    expect(secondVisit, hasLength(6));
    expect(supportedQuestions.containsAll(secondVisit), isTrue);
    expect(secondVisit.any(tagalogQuestions.contains), isTrue);
    expect(secondVisit.any(englishQuestions.contains), isTrue);
    final secondTagalogCount = secondVisit
        .where(tagalogQuestions.contains)
        .length;
    expect(secondTagalogCount, isNot(firstTagalogCount));
    expect(secondVisit, isNot(firstVisit));
  });

  testWidgets('suggestions show when reopening a saved conversation', (
    tester,
  ) async {
    const userId = 'assistant-suggestions-history-user';
    SharedPreferences.setMockInitialValues({
      'borrower_assistant_conversation_$userId': jsonEncode({
        'startedAt': DateTime.now().millisecondsSinceEpoch,
        'messages': [
          {
            'text': 'Anong equipment ang available?',
            'fromUser': true,
            'items': [],
          },
          {'text': 'May available na items.', 'fromUser': false, 'items': []},
        ],
      }),
    });
    final auth = AuthProvider.forTesting(
      currentUser: UserModel(
        id: userId,
        fullName: 'Test Borrower',
        email: 'borrower@example.test',
        role: UserRole.student,
        idNumber: 'TEST-001',
      ),
    );
    final equipment = EquipmentProvider();
    addTearDown(auth.dispose);
    addTearDown(equipment.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: equipment),
        ],
        child: const MaterialApp(home: BorrowerAssistantScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('May available na items.'), findsOneWidget);
    expect(find.byKey(const Key('assistant-suggestions-list')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('assistant-suggestions-list')),
        matching: find.byType(ActionChip),
      ),
      findsWidgets,
    );
  });

  testWidgets('item replies use phone or tablet columns and expand correctly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'answer': 'I found 3 cameras.',
          'items': [
            {
              'id': 'camera-1',
              'name': 'Camera One',
              'category': 'Cameras',
              'location': 'Room 1',
              'tag': 'CAM-001',
              'status': 'Available',
            },
            {
              'id': 'camera-2',
              'name': 'Camera Two',
              'category': 'Cameras',
              'location': 'Room 2',
              'tag': 'CAM-002',
              'status': 'Available',
            },
            {
              'id': 'camera-3',
              'name': 'Camera Three',
              'category': 'Cameras',
              'location': 'Room 3',
              'tag': 'CAM-003',
              'status': 'Available',
            },
          ],
        }),
        200,
      ),
    );
    addTearDown(client.close);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider.forTesting()),
          ChangeNotifierProvider(create: (_) => EquipmentProvider()),
        ],
        child: MaterialApp(
          home: BorrowerAssistantScreen(
            service: BorrowerAssistantService(
              client: client,
              getIdToken: () async => 'test-token',
              apiUrl: 'https://example.test',
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'Cameras');
    await tester.tap(find.byKey(const Key('borrower-assistant-send')));
    await tester.pumpAndSettle();

    expect(find.text('Camera One'), findsOneWidget);
    expect(find.text('Camera Two'), findsOneWidget);
    expect(find.text('Camera Three'), findsNothing);
    expect(find.text('Show 1 more'), findsOneWidget);

    final firstCard = find.byKey(
      const Key('assistant-landscape-item-camera-1'),
    );
    final secondCard = find.byKey(
      const Key('assistant-landscape-item-camera-2'),
    );
    final phoneFirstRect = tester.getRect(firstCard);
    final phoneSecondRect = tester.getRect(secondCard);
    expect(phoneSecondRect.left, closeTo(phoneFirstRect.left, 0.01));
    expect(phoneSecondRect.top, greaterThanOrEqualTo(phoneFirstRect.bottom));
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(768, 1024);
    await tester.pumpAndSettle();
    expect(
      MediaQuery.sizeOf(
        tester.element(find.byType(BorrowerAssistantScreen)),
      ).width,
      768,
    );

    final tabletFirstRect = tester.getRect(firstCard);
    final tabletSecondRect = tester.getRect(secondCard);
    expect(tabletSecondRect.left, greaterThan(tabletFirstRect.left));
    expect(tabletSecondRect.top, closeTo(tabletFirstRect.top, 0.01));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('assistant-show-more-items')));
    await tester.pumpAndSettle();

    expect(find.text('Camera Three'), findsOneWidget);
    expect(find.text('Hide'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('assistant-show-more-items')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('assistant-show-more-items')));
    await tester.pumpAndSettle();

    expect(find.text('Camera Three'), findsNothing);
    expect(find.text('Show 1 more'), findsOneWidget);
  });

  testWidgets('delete conversation menu clears messages and saved data', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const userId = 'delete-conversation-test-user';
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider.forTesting(
          currentUser: UserModel(
            id: userId,
            fullName: 'Test Borrower',
            email: 'borrower@example.test',
            role: UserRole.student,
            idNumber: 'DELETE-001',
            mustChangePassword: false,
          ),
        ),
        child: MaterialApp(home: const BorrowerAssistantScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('assistant-conversation-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-conversation-menu-item')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-conversation-confirm')));
    await tester.pumpAndSettle();

    expect(await BorrowerAssistantConversationStore.load(userId), isNull);
  });
}
