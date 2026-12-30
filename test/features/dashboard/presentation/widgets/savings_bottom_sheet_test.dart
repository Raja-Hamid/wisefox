import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';

import '../../../../helpers/pump_app.dart';
import '../savings_test_helpers.dart';

void main() {
  final today = DateTime(2026, 10, 18, 9, 30);
  DateTime clock() => today;

  late SavingEntity? result;
  late bool closed;

  Future<void> open(
    WidgetTester tester, {
    SavingEntity? initial,
    String currency = 'PKR',
  }) async {
    usePhoneSurface(tester);
    result = null;
    closed = false;
    await tester.pumpApp(
      OpenerPage(
        onOpen: (context) async {
          result = await showCupertinoModalPopup<SavingEntity>(
            context: context,
            builder:
                (_) => CupertinoPopupSurface(
                  child: SavingsBottomSheet(
                    initial: initial,
                    currency: currency,
                    clock: clock,
                  ),
                ),
          );
          closed = true;
        },
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('savings-sheet-save')));
    await tester.pumpAndSettle();
  }

  Future<void> fillValid(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('savings-category-vehicle')));
    await tester.enterText(fieldTitled('Description'), '  New car  ');
    await tester.enterText(fieldTitled('Total amount (Rs.)'), '5000');
    await tester.pump();
  }

  test('the default deadline is six months out', () {
    expect(
      SavingsBottomSheet.defaultDeadline(DateTime(2026, 10, 18)),
      DateTime(2027, 4, 18),
    );
  });

  testWidgets('add mode prefills a valid deadline six months out', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('New goal'), findsOneWidget);
    expect(find.text('18 Apr 2027'), findsOneWidget);
    await fillValid(tester);
    await save(tester);
    expect(closed, isTrue);
    expect(
      result,
      SavingEntity(
        category: SavingsCategory.vehicle,
        description: 'New car',
        totalAmount: 5000,
        savedAmount: 0,
        deadline: DateTime(2027, 4, 18),
      ),
    );
  });

  testWidgets('opening the date picker and tapping Done without scrolling '
      'keeps a valid deadline', (tester) async {
    await open(tester);
    await fillValid(tester);
    final deadline = fieldTitled('Deadline');
    await tester.ensureVisible(deadline);
    await tester.tap(deadline);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('date-picker-done')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(CupertinoDatePicker), findsNothing);
    expect(find.text('Deadline must be in the future'), findsNothing);

    await save(tester);
    expect(result?.deadline, DateTime(2027, 4, 18));
  });

  testWidgets('a saved amount above the total is rejected', (tester) async {
    await open(tester);
    await fillValid(tester);
    await tester.enterText(fieldTitled('Saved amount (Rs.)'), '6000');
    await save(tester);
    expect(
      find.text('Saved amount cannot exceed the total amount'),
      findsOneWidget,
    );
    expect(closed, isFalse);

    await tester.enterText(fieldTitled('Saved amount (Rs.)'), '1500.50');
    await save(tester);
    expect(result?.savedAmount, 1500.5);
  });

  testWidgets('empty fields and a missing category show inline errors', (
    tester,
  ) async {
    await open(tester);
    await save(tester);
    expect(find.text('Description is required'), findsOneWidget);
    expect(find.text('Amount is required'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('savings-category-error')),
      findsOneWidget,
    );
    expect(find.byType(CupertinoAlertDialog), findsNothing);
    expect(closed, isFalse);

    await tester.tap(find.byKey(const ValueKey('savings-category-vehicle')));
    await tester.pump();
    expect(find.byKey(const ValueKey('savings-category-error')), findsNothing);
  });

  testWidgets('invalid amounts are rejected', (tester) async {
    await open(tester);
    await fillValid(tester);
    await tester.enterText(fieldTitled('Total amount (Rs.)'), '12.345');
    await save(tester);
    expect(find.text('Use at most 2 decimal places'), findsOneWidget);
    await tester.enterText(fieldTitled('Total amount (Rs.)'), '0');
    await save(tester);
    expect(find.text('Amount must be greater than 0'), findsOneWidget);
    expect(closed, isFalse);
  });

  group('edit mode', () {
    final goal = SavingEntity(
      id: 'g-1',
      category: SavingsCategory.property,
      description: 'Flat',
      totalAmount: 9000,
      savedAmount: 1200,
      deadline: DateTime(2027, 1, 15),
    );

    testWidgets('prefills, shows the saved amount read-only and labels '
        'amounts in the user currency', (tester) async {
      await open(tester, initial: goal, currency: 'USD');
      expect(find.text('Edit goal'), findsOneWidget);
      expect(find.text('Total amount (\$)'), findsOneWidget);
      expect(find.text('Saved amount (\$)'), findsOneWidget);
      expect(find.textContaining('(Rs.)'), findsNothing);
      final saved = tester.widget<CupertinoTextField>(
        fieldTitled('Saved amount (\$)'),
      );
      expect(saved.readOnly, isTrue);
      expect(saved.controller!.text, '1,200');
      expect(find.text('15 Jan 2027'), findsOneWidget);

      await tester.enterText(fieldTitled('Description'), 'Bigger flat');
      await tester.enterText(fieldTitled('Total amount (\$)'), '12000');
      await save(tester);
      expect(
        result,
        goal.copyWith(description: 'Bigger flat', totalAmount: 12000),
      );
    });

    testWidgets('a total below the saved amount is rejected', (tester) async {
      await open(tester, initial: goal);
      await tester.enterText(fieldTitled('Total amount (Rs.)'), '1000');
      await save(tester);
      expect(
        find.text('Total cannot be less than the Rs. 1,200 already saved'),
        findsOneWidget,
      );
      expect(closed, isFalse);
    });

    testWidgets('an overdue goal can keep its past deadline', (tester) async {
      await open(
        tester,
        initial: goal.copyWith(deadline: DateTime(2026, 1, 1)),
      );
      await save(tester);
      expect(result?.deadline, DateTime(2026, 1, 1));
    });
  });

  testWidgets('amounts accept a decimal comma and thousands commas', (
    tester,
  ) async {
    await open(tester);
    await fillValid(tester);
    await tester.enterText(fieldTitled('Total amount (Rs.)'), '2,500');
    await tester.enterText(fieldTitled('Saved amount (Rs.)'), '12,5');
    await save(tester);
    expect(find.text('Please enter a valid amount'), findsNothing);
    expect(result?.totalAmount, 2500);
    expect(result?.savedAmount, 12.5);
  });

  testWidgets('after a failed save, corrected fields clear their errors', (
    tester,
  ) async {
    await open(tester);
    await save(tester);
    expect(find.text('Amount is required'), findsOneWidget);
    expect(find.text('Description is required'), findsOneWidget);
    await tester.enterText(fieldTitled('Total amount (Rs.)'), '1000');
    await tester.pump();
    expect(find.text('Amount is required'), findsNothing);
    expect(find.text('Description is required'), findsOneWidget);
    await tester.enterText(fieldTitled('Description'), 'Exam fees');
    await tester.pump();
    expect(find.text('Description is required'), findsNothing);
    expect(closed, isFalse);
  });

  testWidgets('a failed save on a small screen scrolls to the first error', (
    tester,
  ) async {
    await open(tester);
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpAndSettle();
    final scroll = find.byKey(const ValueKey('savings-sheet-scroll'));
    await tester.drag(scroll, const Offset(0, -600));
    await tester.pumpAndSettle();
    final category = find.byKey(const ValueKey('savings-category-vehicle'));
    final top = tester.getRect(scroll).top;
    expect(tester.getRect(category).top, lessThan(top));
    await save(tester);
    expect(tester.getRect(category).top, greaterThanOrEqualTo(top - .5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a category is announced by its full name and selection', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await tester.tap(
      find.byKey(const ValueKey('savings-category-electronicGadget')),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Electronic Gadget')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    semantics.dispose();
  });
}
