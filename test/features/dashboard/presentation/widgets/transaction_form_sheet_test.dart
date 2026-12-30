import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/amount_entry.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_form_sheet.dart';

import '../../../../helpers/pump_app.dart';

/// 10:30 on 15 Mar 2026, local time.
final DateTime now = DateTime(2026, 3, 15, 10, 30);

class _Opened {
  Object? result;
  bool closed = false;
}

void main() {
  Finder field(String key) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(CupertinoTextField),
  );

  /// Opens the sheet from a button, like the screen does, and records what
  /// it closes with.
  Future<_Opened> open(
    WidgetTester tester, {
    bool income = false,
    IncomeEntity? initialIncome,
    SpendingEntity? initialSpending,
    String currency = 'PKR',
  }) async {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final opened = _Opened();
    await tester.pumpApp(
      Builder(
        builder:
            (context) => CupertinoPageScaffold(
              child: Center(
                child: CupertinoButton(
                  child: const Text('open'),
                  onPressed: () async {
                    opened.result =
                        income
                            ? await TransactionFormSheet.showIncome(
                              context,
                              initial: initialIncome,
                              currency: currency,
                              clock: () => now,
                            )
                            : await TransactionFormSheet.showSpending(
                              context,
                              initial: initialSpending,
                              currency: currency,
                              clock: () => now,
                            );
                    opened.closed = true;
                  },
                ),
              ),
            ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return opened;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  /// Types [amount] on the number pad, replacing what is there.
  Future<void> typeAmount(WidgetTester tester, String amount) async {
    // The pad gives way to the keyboard while the description has focus.
    if (find.byType(AmountKeypad).evaluate().isEmpty) {
      await tapKey(tester, 'transaction-amount');
    }
    await tester.longPress(find.byKey(const ValueKey('keypad-delete')));
    await tester.pumpAndSettle();
    for (final c in amount.split('')) {
      await tester.tap(find.byKey(ValueKey('keypad-${c == '.' ? 'dot' : c}')));
      await tester.pump();
    }
  }

  String shownAmount(WidgetTester tester) =>
      tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('transaction-amount')),
              matching: find.byType(Text),
            ),
          )
          .map((text) => text.data)
          .join();

  Future<void> save(WidgetTester tester) => tapKey(tester, 'transaction-save');

  group('validation', () {
    testWidgets('an empty spending form shows every error and stays open', (
      tester,
    ) async {
      final opened = await open(tester);
      await save(tester);
      expect(find.text('Amount is required'), findsOneWidget);
      expect(find.text('Description is required'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('transaction-category-error')),
        findsOneWidget,
      );
      expect(find.text(TransactionFormSheet.categoryRequired), findsOneWidget);
      expect(opened.closed, isFalse);
      expect(find.byType(TransactionFormSheet), findsOneWidget);
    });

    testWidgets('a zero amount is rejected', (tester) async {
      final opened = await open(tester);
      await tapKey(tester, 'transaction-category-food');
      await typeAmount(tester, '0');
      await tester.enterText(field('transaction-description'), 'Lunch');
      await save(tester);
      expect(find.text('Amount must be greater than 0'), findsOneWidget);
      expect(opened.closed, isFalse);
    });

    testWidgets('a stored negative amount or a third decimal is rejected', (
      tester,
    ) async {
      // The pad can type neither, but an entry being edited could hold one.
      final opened = await open(
        tester,
        initialSpending: SpendingEntity(
          id: 's1',
          category: SpendingCategory.food,
          amount: -50,
          description: 'Lunch',
          date: now,
        ),
      );
      await save(tester);
      expect(find.text('Amount must be greater than 0'), findsOneWidget);
      expect(opened.closed, isFalse);

      tester
          .widget<AmountDisplay>(
            find.byKey(const ValueKey('transaction-amount')),
          )
          .controller
          .text = '12.345';
      await tester.pumpAndSettle();
      await save(tester);
      expect(find.text('Use at most 2 decimal places'), findsOneWidget);
      expect(opened.closed, isFalse);
    });

    testWidgets('no category shows the inline category error only', (
      tester,
    ) async {
      final opened = await open(tester);
      await typeAmount(tester, '10');
      await tester.enterText(field('transaction-description'), 'Lunch');
      await save(tester);
      expect(find.text(TransactionFormSheet.categoryRequired), findsOneWidget);
      expect(find.text('Amount is required'), findsNothing);
      expect(opened.closed, isFalse);

      // Choosing one clears the error.
      await tapKey(tester, 'transaction-category-shopping');
      expect(find.text(TransactionFormSheet.categoryRequired), findsNothing);
    });

    testWidgets('the income description is optional but length-checked', (
      tester,
    ) async {
      final opened = await open(tester, income: true);
      await tapKey(tester, 'transaction-category-salary');
      await typeAmount(tester, '10');
      await tester.enterText(field('transaction-description'), 'x' * 121);
      await save(tester);
      expect(
        find.textContaining('Description must be at most'),
        findsOneWidget,
      );
      expect(opened.closed, isFalse);
    });

    testWidgets('the number pad types an amount, groups it and stops at 2 '
        'decimals', (tester) async {
      await open(tester);
      expect(shownAmount(tester), 'Rs. 0');
      await typeAmount(tester, '12500.5');
      expect(shownAmount(tester), 'Rs. 12,500.5');
      await typeAmount(tester, '12.345');
      expect(shownAmount(tester), 'Rs. 12.34');
      await typeAmount(tester, '1.2.5');
      expect(shownAmount(tester), 'Rs. 1.25');
      await tester.tap(find.byKey(const ValueKey('keypad-delete')));
      await tester.pump();
      expect(shownAmount(tester), 'Rs. 1.2');
      // Never the system keyboard.
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('the number pad gives way to the keyboard for the '
        'description', (tester) async {
      await open(tester);
      expect(find.byType(AmountKeypad), findsOneWidget);
      await tester.tap(field('transaction-description'));
      await tester.pumpAndSettle();
      expect(find.byType(AmountKeypad), findsNothing);
      // Tapping the amount brings it back.
      await tapKey(tester, 'transaction-amount');
      expect(find.byType(AmountKeypad), findsOneWidget);

      // So does hiding the keyboard, which keeps the focus on Android.
      await tester.tap(field('transaction-description'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
      await tester.pumpAndSettle();
      expect(find.byType(AmountKeypad), findsNothing);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.byType(AmountKeypad), findsOneWidget);
    });

    testWidgets('saving without an amount while typing the description brings '
        'the number pad back', (tester) async {
      await open(tester);
      await tester.tap(field('transaction-description'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(find.text('Amount is required'), findsOneWidget);
      expect(find.byType(AmountKeypad), findsOneWidget);
    });

    testWidgets('a future-dated entry cannot be saved', (tester) async {
      final opened = await open(
        tester,
        initialSpending: SpendingEntity(
          id: 's1',
          category: SpendingCategory.food,
          amount: 5,
          description: 'Tea',
          date: now.add(const Duration(days: 2)),
        ),
      );
      await save(tester);
      expect(find.text(TransactionFormSheet.futureDate), findsOneWidget);
      expect(opened.closed, isFalse);

      // Choosing a valid date clears the error.
      await tapKey(tester, 'transaction-date');
      await tapKey(tester, 'transaction-date-done');
      expect(find.text(TransactionFormSheet.futureDate), findsNothing);
      expect(find.text('Today'), findsOneWidget);
    });
  });

  group('categories and labels', () {
    testWidgets('incomes offer every type, including Pocket Money and Other', (
      tester,
    ) async {
      await open(tester, income: true);
      for (final type in IncomeType.values) {
        expect(
          find.byKey(ValueKey('transaction-category-${type.name}')),
          findsOneWidget,
        );
      }
      expect(find.text('Pocket money'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      expect(find.text('Add income'), findsOneWidget);
      expect(find.text('Optional'), findsOneWidget);
      expect(find.text('Save income'), findsOneWidget);
    });

    testWidgets('spendings offer every category', (tester) async {
      await open(tester);
      for (final category in SpendingCategory.values) {
        expect(
          find.byKey(ValueKey('transaction-category-${category.name}')),
          findsOneWidget,
        );
      }
      expect(find.text('Add spending'), findsOneWidget);
      expect(find.text('Save spending'), findsOneWidget);
    });

    testWidgets('shortened categories keep their full name for screen '
        'readers', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.bySemanticsLabel('Transportation'), findsOneWidget);
      expect(find.bySemanticsLabel('Entertainment'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets("the amount uses the user's currency", (tester) async {
      await open(tester, currency: 'USD');
      expect(shownAmount(tester), r'$ 0');
    });

    testWidgets('the date defaults to now', (tester) async {
      await open(tester);
      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets('the sheet is 88% of the screen and pads for the keyboard', (
      tester,
    ) async {
      await open(tester);
      expect(
        tester.getSize(find.byType(TransactionFormSheet)).height,
        moreOrLessEquals(873 * 0.88),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
      await tester.pumpAndSettle();
      // The scroll viewport ends above the keyboard.
      final viewport = tester.getRect(
        find.byKey(const ValueKey('transaction-form-scroll')),
      );
      expect(viewport.bottom, lessThanOrEqualTo(873 - 300 + 0.5));
    });

    for (final income in [false, true]) {
      testWidgets('a focused description scrolls above the keyboard '
          '(${income ? 'income' : 'spending'})', (tester) async {
        await open(tester, income: income);
        tester.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
        await tester.pumpAndSettle();
        await tester.showKeyboard(field('transaction-description'));
        await tester.pumpAndSettle();
        final rect = tester.getRect(
          find.byKey(const ValueKey('transaction-description')),
        );
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(873 - 336 + 0.5));
      });
    }

    testWidgets('a description focused before the keyboard opens scrolls '
        'above it', (tester) async {
      await open(tester);
      await tester.showKeyboard(field('transaction-description'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
      await tester.pumpAndSettle();
      final rect = tester.getRect(
        find.byKey(const ValueKey('transaction-description')),
      );
      expect(rect.bottom, lessThanOrEqualTo(873 - 336 + 0.5));
    });

    testWidgets('after a failed save, a corrected amount clears its error', (
      tester,
    ) async {
      final opened = await open(tester);
      await save(tester);
      expect(find.text('Amount is required'), findsOneWidget);
      await typeAmount(tester, '5000');
      await tester.pump();
      expect(find.text('Amount is required'), findsNothing);
      // Untouched fields keep their error until they are fixed.
      expect(find.text('Description is required'), findsOneWidget);
      await tester.enterText(field('transaction-description'), 'Rent');
      await tester.pump();
      expect(find.text('Description is required'), findsNothing);
      expect(opened.closed, isFalse);
    });

    testWidgets('before any save, typing shows no errors', (tester) async {
      await open(tester);
      await typeAmount(tester, '0');
      await tester.pump();
      expect(find.text('Amount must be greater than 0'), findsNothing);
    });
  });

  for (final income in [false, true]) {
    testWidgets('fits 360x640 at 160% text size, errors included '
        '(${income ? 'income' : 'spending'})', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, income: income);
      tester.view.physicalSize = const Size(720, 1280);
      tester.view.devicePixelRatio = 2;
      // Any overflow fails the test.
      await tester.pumpAndSettle();
      await save(tester);
      expect(find.text('Amount is required').hitTestable(), findsOneWidget);
    });
  }

  for (final size in const [Size(393, 873), Size(360, 640)]) {
    testWidgets('meets the tap target, label and contrast guidelines at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpAndSettle();
      await tapKey(tester, 'transaction-category-food');
      await save(tester);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }

  group('result', () {
    testWidgets('adding a spending closes with the new entry', (tester) async {
      final opened = await open(tester);
      await tapKey(tester, 'transaction-category-food');
      await typeAmount(tester, '1500.5');
      await tester.enterText(field('transaction-description'), '  Lunch  ');
      await save(tester);
      expect(opened.closed, isTrue);
      expect(
        opened.result,
        SpendingEntity(
          category: SpendingCategory.food,
          amount: 1500.5,
          description: 'Lunch',
          date: now,
        ),
      );
      expect(find.byType(TransactionFormSheet), findsNothing);
    });

    testWidgets('adding an income without a description closes with null '
        'description', (tester) async {
      final opened = await open(tester, income: true);
      await tapKey(tester, 'transaction-category-pocketMoney');
      await typeAmount(tester, '200');
      await save(tester);
      expect(
        opened.result,
        IncomeEntity(type: IncomeType.pocketMoney, amount: 200, date: now),
      );
    });

    testWidgets('editing an income prefills it and keeps its id', (
      tester,
    ) async {
      final initial = IncomeEntity(
        id: 'i1',
        type: IncomeType.salary,
        amount: 1500,
        description: 'March',
        date: DateTime(2026, 3, 1, 9),
      );
      final opened = await open(tester, income: true, initialIncome: initial);
      expect(find.text('Edit income'), findsOneWidget);
      expect(shownAmount(tester), 'Rs. 1,500');
      expect(find.text('March'), findsOneWidget);
      expect(find.text('1 Mar 2026'), findsOneWidget);

      await typeAmount(tester, '2000.25');
      await tapKey(tester, 'transaction-category-business');
      await save(tester);
      expect(
        opened.result,
        initial.copyWith(type: IncomeType.business, amount: 2000.25),
      );
    });

    testWidgets('editing a spending without changes returns the same entry', (
      tester,
    ) async {
      final initial = SpendingEntity(
        id: 's1',
        category: SpendingCategory.transportation,
        amount: 12.5,
        description: 'Uber',
        date: DateTime(2026, 3, 10, 18),
      );
      final opened = await open(tester, initialSpending: initial);
      expect(find.text('Edit spending'), findsOneWidget);
      expect(shownAmount(tester), 'Rs. 12.5');
      await save(tester);
      expect(opened.result, initial);
    });

    testWidgets('dismissing the sheet closes with null', (tester) async {
      final opened = await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(opened.closed, isTrue);
      expect(opened.result, isNull);
    });
  });

  test('amountText drops needless zeros', () {
    expect(TransactionFormSheet.amountText(1500), '1500');
    expect(TransactionFormSheet.amountText(12.5), '12.5');
    expect(TransactionFormSheet.amountText(12.05), '12.05');
    expect(TransactionFormSheet.amountText(0.1), '0.1');
  });

  test('DecimalAmountFormatter keeps one point and a leading minus', () {
    const f = DecimalAmountFormatter();
    TextEditingValue run(String old, String next) => f.formatEditUpdate(
      TextEditingValue(text: old),
      TextEditingValue(text: next),
    );
    expect(run('', '12.5').text, '12.5');
    expect(run('12.5', '12.5.').text, '12.5');
    expect(run('', '-3').text, '-3');
    expect(run('1', '1-').text, '1');
    expect(run('', '7,25').text, '7.25');
  });

  test('DecimalAmountFormatter: decimal comma vs thousands separators', () {
    const f = DecimalAmountFormatter();
    TextEditingValue run(String old, String next) => f.formatEditUpdate(
      TextEditingValue(text: old),
      TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      ),
    );
    // A comma just typed, or one followed by at most 2 digits, is a point.
    expect(run('12', '12,').text, '12.');
    expect(run('', '12,5').text, '12.5');
    expect(run('', '1,50').text, '1.50');
    // Grouping commas are dropped, so 2,500 is never read as 2.5.
    expect(run('', '2,500').text, '2500');
    expect(run('', '1,234,567.89').text, '1234567.89');
    expect(run('', '1,234,567.89').selection.baseOffset, 10);
    expect(run('', '-2,500').text, '-2500');
    expect(run('', ' 1 000 ').text, '1000');
    // Anything else keeps the old text.
    expect(run('12.5', '12.5,').text, '12.5');
    expect(run('1', '1,2,3').text, '1');
    expect(run('', '12,3456').text, '');
    expect(DecimalAmountFormatter.normalize('2,500'), '2500');
    expect(DecimalAmountFormatter.normalize('abc'), isNull);
  });
}
