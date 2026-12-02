import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/widgets/app_notice.dart';

void main() {
  testWidgets('success notices use a filled green card', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => AppNotice.show(
                context,
                'Request submitted.',
                type: AppNoticeType.success,
              ),
              child: const Text('Show notice'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show notice'));
    await tester.pump();

    final card = tester.widget<Container>(
      find.byKey(const Key('app-notice-card')),
    );
    final decoration = card.decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFF22845A));
    expect(find.text('Request submitted.'), findsOneWidget);
  });
}
