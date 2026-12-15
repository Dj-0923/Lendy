// ════════════════════════════════════════════════════════════════════════════
//  TEST FILE — this is NOT part of the running app.
//
//  Everything in the test/ folder is only executed when you type
//  `flutter test` in the terminal. It is never compiled into the APK, so it
//  cannot change anything you see on your phone.
//
//  What this file protects against:
//    1. The Year level and Block dropdowns must sit side by side and only offer
//       their supported options.
//    2. The Gender dropdown must look identical to the text fields above it
//       and must never move when an option is chosen.
//    3. The College dropdown offers the supported programmes without changing
//       the size of its field, and the Profile screen shortens long saved values.
//
//  Run just this file:  flutter test test/account_info_test.dart
//  Run every test:      flutter test
// ════════════════════════════════════════════════════════════════════════════
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/models/user_model.dart';
import 'package:lendy/providers/auth_provider.dart';
import 'package:lendy/screens/account_info_screen.dart';
import 'package:lendy/utils/college_programs.dart';
import 'package:lendy/utils/text_formatters.dart';
import 'package:lendy/utils/year_level.dart';
import 'package:lendy/widgets/plain_text_field.dart';
import 'package:provider/provider.dart';

void main() {
  // These four are plain unit tests: no widgets, just the year-level rules
  // in lib/utils/year_level.dart.
  group('year level', () {
    test('each digit becomes its ordinal label', () {
      expect(yearLevelToLabel('1'), '1st year');
      expect(yearLevelToLabel('2'), '2nd year');
      expect(yearLevelToLabel('3'), '3rd year');
      expect(yearLevelToLabel('4'), '4th year');
      expect(yearLevelToLabel('5'), '5th year');
    });

    test('non numeric or out of range has no label', () {
      for (final bad in [
        '',
        ' ',
        '0',
        '6',
        '7',
        '9',
        'abc',
        '1a',
        '12',
        null,
      ]) {
        expect(yearLevelToLabel(bad), isNull, reason: 'accepted "$bad"');
      }
    });

    test('a stored label round-trips back to its digit', () {
      for (final digit in yearLevelOptions) {
        expect(yearLevelToDigit(yearLevelToLabel(digit)), digit);
      }
      expect(yearLevelToDigit('1st year'), '1');
      expect(yearLevelToDigit('3rd year'), '3');
      expect(yearLevelToDigit('5th year'), '5');
    });

    test('validator rejects anything outside 1-5', () {
      expect(validateYearLevel(''), 'Year level is required');
      expect(validateYearLevel('1'), isNull);
      expect(validateYearLevel('5'), isNull);
      expect(validateYearLevel('0'), yearLevelRangeMessage);
      expect(validateYearLevel('6'), yearLevelRangeMessage);
      expect(validateYearLevel('abc'), yearLevelRangeMessage);
    });
  });

  // Plain unit tests for the Profile screen's college shortening rule. This is
  // display-only: the value stored on the user record is never changed.
  group('college shown on the profile', () {
    test(
      'student Course dropdown options match the requested order and labels',
      () {
        expect(
          collegeProgramOptions.map((program) => program.menuLabel).toList(),
          [
            'BS Information Technology (BSIT)',
            'BS Computer Science (BSCS)',
            'BS Criminology (BSCRIM)',
            'BS Nursing (BSN)',
            'BS Psychology (BS Psychology)',
            'BS Accountancy (BSA)',
            'BS Civil Engineering (BSCE)',
            'Bachelor of Elementary Education (BEEd)',
            'Bachelor of Secondary Education (BSEd)',
            'BS Hospitality Management (BSHM)',
          ],
        );
      },
    );

    test('unlisted short college values are unchanged', () {
      expect(collegeDisplay('BSIT'), 'BSIT');
      expect(countLetters('BS COMPUTER ENGINEERING'), 21);
      expect(
        collegeDisplay('BS COMPUTER ENGINEERING'),
        'BS COMPUTER ENGINEERING',
      );
    });

    test(
      'supported student courses and faculty colleges display shortcuts',
      () {
        for (final program in collegeProgramOptions) {
          expect(collegeDisplay(program.full), program.short);
          expect(collegeDisplay(program.short), program.short);
        }
        for (final college in facultyCollegeOptions) {
          expect(collegeDisplay(college.full), college.short);
          expect(collegeDisplay(college.short), college.short);
        }
        expect(collegeDisplay('College of Health Sciences'), 'COHS');
        expect(collegeDisplay('College of Human Sciences'), 'CHS');
      },
    );

    test('a longer title falls back to the programme shortcut', () {
      expect(
        collegeDisplay('BACHELOR OF TECHNICAL-VOCATIONAL TEACHER EDUCATION'),
        'BTVTEd',
      );
      expect(collegeDisplay('BACHELOR OF ELEMENTARY EDUCATION'), 'BEEd');
      expect(collegeDisplay('BS INFORMATION TECHNOLOGY'), 'BSIT');
      // 21 letters, so this one is still shown in full.
      expect(
        collegeDisplay('BS MARKETING MANAGEMENT'),
        'BS MARKETING MANAGEMENT',
      );
    });

    // Students type the long wording, not the listed title, so the shortcut is
    // found even when the value is not an exact match for any programme.
    test('a long wording still resolves to the shortcut', () {
      expect(
        collegeDisplay(
          'BACHELOR OF SCIENCE IN INFORMATION IN TECHNOLOGY AND EDUCATION',
        ),
        'BSIT',
      );
      expect(
        collegeDisplay('BACHELOR OF SCIENCE IN INFORMATION TECHNOLOGY'),
        'BSIT',
      );
      expect(collegeDisplay('BS INFORMATION TECHNOLOGY (BSIT)'), 'BSIT');
      // This programme is not one of the selectable student courses.
      expect(
        collegeDisplay('BS COMPUTER ENGINEERING'),
        'BS COMPUTER ENGINEERING',
      );
      expect(
        collegeDisplay('BACHELOR OF SCIENCE IN COMPUTER ENGINEERING'),
        'BSCpE',
      );
    });

    // "Electronics" must not be read as "Electrical".
    test('similar programmes are not confused', () {
      expect(
        collegeDisplay('BACHELOR OF SCIENCE IN ELECTRONICS ENGINEERING'),
        'BS Electronics Engineering',
      );
      expect(
        collegeDisplay('BACHELOR OF SCIENCE IN ELECTRICAL ENGINEERING'),
        'BS Electrical Engineering',
      );
    });

    test('the shortcut is found whether it or the title was saved', () {
      // Typing "BSIT" and saving the full title end up displaying the same.
      expect(
        collegeDisplay('BSIT'),
        collegeDisplay('BS Information Technology'),
      );
    });

    test('an unlisted value is trimmed on a word boundary', () {
      // Never leaves half a word hanging.
      expect(
        collegeDisplay('SOME VERY LONG COURSE NAME THAT IS NOT LISTED'),
        'SOME VERY LONG COURSE...',
      );
    });

    test('an empty value stays empty', () {
      expect(collegeDisplay(null), '');
      expect(collegeDisplay('   '), '');
    });
  });

  // The rest drive the real widget and measure the rendered controls.
  group('AccountInfoScreen', () {
    // Finds a text field by the grey hint inside it. Matched loosely so a
    // longer hint can be added later without breaking these tests.
    Finder fieldWithHint(String hint) => find.byWidgetPredicate(
      (w) =>
          w is InputDecorator && (w.decoration.hintText ?? '').contains(hint),
    );

    // The actual typing area of a text field (the part that holds the text).
    Finder dropdownField(String label) {
      final anchor = find
          .ancestor(
            of: find.byTooltip('Select $label'),
            matching: find.byType(MenuAnchor),
          )
          .first;
      return find
          .descendant(of: anchor, matching: find.byType(InputDecorator))
          .first;
    }

    // The gender dropdown is a menu anchored to its decorated field.
    final genderArrow = find.byTooltip('Select Gender');
    final genderField = find
        .ancestor(of: genderArrow, matching: find.byType(MenuAnchor))
        .first;

    // The bordered box around the gender dropdown.
    final genderBorder = find
        .descendant(of: genderField, matching: find.byType(InputDecorator))
        .first;

    // Builds the Account Info screen inside the test's fake phone.
    Future<void> pumpScreen(WidgetTester tester, {AuthProvider? auth}) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => auth ?? AuthProvider.forTesting(),
          child: const MaterialApp(home: AccountInfoScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('student year level and block are side-by-side dropdowns', (
      tester,
    ) async {
      await pumpScreen(tester);
      final yearLevel = find.byTooltip('Select Year level');
      final block = find.byTooltip('Select Block');
      final yearLevelAnchor = find
          .ancestor(of: yearLevel, matching: find.byType(MenuAnchor))
          .first;
      final blockAnchor = find
          .ancestor(of: block, matching: find.byType(MenuAnchor))
          .first;

      expect(yearLevel, findsOneWidget);
      expect(block, findsOneWidget);

      final yearRect = tester.getRect(yearLevelAnchor);
      final blockRect = tester.getRect(blockAnchor);
      expect(yearRect.left, lessThan(blockRect.left));
      expect(yearRect.top, blockRect.top);

      await tester.ensureVisible(yearLevel);
      await tester.pumpAndSettle();
      await tester.tap(yearLevel);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(5));
      for (final option in yearLevelOptions) {
        expect(find.text(option), findsOneWidget);
      }

      await tester.tap(find.text('3').last);
      await tester.pumpAndSettle();
      await tester.tap(block);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(11));
      for (final option in List.generate(11, (index) => '${index + 1}')) {
        expect(find.text(option).last, findsOneWidget);
      }

      final menuViewport = find.byType(SingleChildScrollView).last;
      final blockField = find
          .descendant(of: blockAnchor, matching: find.byType(InputDecorator))
          .first;
      expect(tester.getSize(menuViewport).height, lessThanOrEqualTo(240));
      expect(
        tester.getRect(menuViewport).overlaps(tester.getRect(blockField)),
        isFalse,
        reason: 'the Block menu should not cover its field',
      );

      await tester.ensureVisible(find.text('11').last);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('11').last).bottom,
        lessThanOrEqualTo(tester.getRect(menuViewport).bottom),
      );
    });

    testWidgets('course options scroll within a fixed-height field', (
      tester,
    ) async {
      await pumpScreen(tester);
      final collegeArrow = find.byTooltip('Select Course');
      final collegeAnchor = find
          .ancestor(of: collegeArrow, matching: find.byType(MenuAnchor))
          .first;
      final collegeField = find
          .descendant(of: collegeAnchor, matching: find.byType(InputDecorator))
          .first;
      final originalRect = tester.getRect(collegeField);

      await tester.tap(collegeArrow);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(10));

      final menuViewport = find.byType(SingleChildScrollView).last;
      expect(tester.getSize(menuViewport).height, lessThanOrEqualTo(240));
      await tester.ensureVisible(find.text('BS Hospitality Management (BSHM)'));
      await tester.pumpAndSettle();
      expect(
        tester
            .getRect(find.text('BS Hospitality Management (BSHM)').last)
            .bottom,
        lessThanOrEqualTo(tester.getRect(menuViewport).bottom),
      );

      await tester.ensureVisible(
        find.text('BS Information Technology (BSIT)').last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('BS Information Technology (BSIT)').last);
      await tester.pumpAndSettle();
      expect(tester.getRect(collegeField), originalRect);
    });

    // The filled boxes must keep their full size: the height the widget
    // declares has to be exactly what actually gets laid out, otherwise the
    // text ends up cramped inside the border.
    testWidgets('text fields render at their full declared height', (
      tester,
    ) async {
      await pumpScreen(tester);

      for (final hint in [
        'e.g. Juan',
        'e.g. Santos',
        'e.g. Dela Cruz',
        'e.g. dhie@gmail.com',
      ]) {
        expect(
          tester.getRect(fieldWithHint(hint)).height,
          PlainTextField.fieldHeight,
          reason: '"$hint" is not ${PlainTextField.fieldHeight} tall',
        );
      }

      expect(
        tester.getRect(dropdownField('Year level')).height,
        PlainTextField.fieldHeight,
      );
      expect(
        tester.getRect(dropdownField('Block')).height,
        PlainTextField.fieldHeight,
      );
      expect(
        tester.getRect(dropdownField('Course')).height,
        PlainTextField.fieldHeight,
      );
    });

    // Two things at once: the gender field must be exactly as tall as the
    // name fields above it, and it must keep the same position and size
    // after each of the three choices is tapped.
    testWidgets('gender field matches the text field design and never moves', (
      tester,
    ) async {
      await pumpScreen(tester);

      final genderRect = tester.getRect(genderBorder);
      final nameRect = tester.getRect(fieldWithHint('e.g. Dela Cruz'));

      expect(
        genderRect.height,
        nameRect.height,
        reason: 'gender field must be the same height as the text fields',
      );

      for (final gender in ['Male', 'Female']) {
        await tester.tap(genderArrow);
        await tester.pumpAndSettle();
        await tester.tap(find.text(gender).last);
        await tester.pumpAndSettle();

        expect(
          tester.getRect(genderField),
          genderRect,
          reason: 'field moved when selecting $gender',
        );
      }
    });

    testWidgets('dropdown arrow stays on the right side of the field', (
      tester,
    ) async {
      await pumpScreen(tester);

      final fieldRect = tester.getRect(genderBorder);
      final arrowRect = tester.getRect(genderArrow);

      expect(arrowRect.center.dx, greaterThan(fieldRect.center.dx));
      expect(arrowRect.right, lessThanOrEqualTo(fieldRect.right));
    });

    testWidgets('gender menu stays below the field after selecting Female', (
      tester,
    ) async {
      await pumpScreen(tester);

      await tester.tap(genderArrow);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Female').last);
      await tester.pumpAndSettle();

      final fieldBottom = tester.getRect(genderBorder).bottom;
      await tester.tap(genderArrow);
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Male').last).dy,
        greaterThanOrEqualTo(fieldBottom),
      );
      expect(
        tester.getTopLeft(find.text('Female').last).dy,
        greaterThanOrEqualTo(fieldBottom),
      );
    });

    // The menu contains only the two supported gender choices.
    testWidgets('gender offers exactly the two expected choices', (
      tester,
    ) async {
      await pumpScreen(tester);

      await tester.tap(genderArrow);
      await tester.pumpAndSettle();

      expect(find.text('Male'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('Prefer not to say'), findsNothing);
      expect(find.text('Bading'), findsNothing);
      expect(find.text('Yombot'), findsNothing);
    });

    testWidgets('only the gender arrow opens the choices menu', (tester) async {
      await pumpScreen(tester);

      final fieldRect = tester.getRect(genderBorder);
      await tester.tapAt(Offset(fieldRect.left + 24, fieldRect.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('Male'), findsNothing);

      await tester.tap(genderArrow);
      await tester.pumpAndSettle();
      expect(find.text('Male'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
    });

    testWidgets('faculty Account Info hides year level and block', (
      tester,
    ) async {
      final auth = AuthProvider.forTesting(
        currentUser: UserModel(
          id: 'faculty-1',
          fullName: 'Faculty User',
          email: 'faculty@example.com',
          role: UserRole.faculty,
          idNumber: 'FAC-001',
        ),
      );

      await pumpScreen(tester, auth: auth);

      expect(find.text('College'), findsOneWidget);
      expect(find.text('Department'), findsNothing);
      expect(find.text('Year level'), findsNothing);
      expect(find.text('Block'), findsNothing);
      expect(fieldWithHint('e.g. 3'), findsNothing);
      expect(fieldWithHint('e.g. 7'), findsNothing);
      expect(find.byTooltip('Select Year level'), findsNothing);
      expect(find.byTooltip('Select Block'), findsNothing);

      await tester.ensureVisible(find.byTooltip('Select College'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Select College'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(8));
      for (final college in facultyCollegeOptions) {
        expect(find.text(college.menuLabel).last, findsOneWidget);
      }
    });
  });
}
