import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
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

    testWidgets('a negative amount is rejected', (tester) async {
      final opened = await open(tester);
      await tapKey(tester, 'transaction-category-food');
      await tester.enterText(field('transaction-amount'), '-50');
      await tester.enterText(field('transaction-description'), 'Lunch');
      await save(tester);
      expect(find.text('Amount must be greater than 0'), findsOneWidget);
      expect(opened.closed, isFalse);
    });

    testWidgets('an amount with 3 decimals is rejected', (tester) async {
      final opened = await open(tester);
      await tapKey(tester, 'transaction-category-food');
      await tester.enterText(field('transaction-amount'), '12.345');
      await tester.enterText(field('transaction-description'), 'Lunch');
      await save(tester);
      expect(find.text('Use at most 2 decimal places'), findsOneWidget);
      expect(opened.closed, isFalse);
    });

    testWidgets('no category shows the inline category error only', (
      tester,
    ) async {
      final opened = await open(tester);
      await tester.enterText(field('transaction-amount'), '10');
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
      await tester.enterText(field('transaction-amount'), '10');
      await tester.enterText(field('transaction-description'), 'x' * 121);
      await save(tester);
      expect(
        find.textContaining('Description must be at most'),
        findsOneWidget,
      );
      expect(opened.closed, isFalse);
    });

    testWidgets('the amount field drops letters and reads a comma as a point', (
      tester,
    ) async {
      await open(tester);
      await tester.enterText(field('transaction-amount'), '12,5');
      expect(
        tester
            .widget<CupertinoTextField>(field('transaction-amount'))
            .controller!
            .text,
        '12.5',
      );
      await tester.enterText(field('transaction-amount'), '12.5a');
      expect(
        tester
            .widget<CupertinoTextField>(field('transaction-amount'))
            .controller!
            .text,
        '12.5',
      );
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
      expect(find.text('Pocket Money'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      expect(find.text('Add Income'), findsOneWidget);
      expect(find.text('Description (optional)'), findsOneWidget);
    });

    testWidgets('spendings offer every category', (tester) async {
      await open(tester);
      for (final category in SpendingCategory.values) {
        expect(
          find.byKey(ValueKey('transaction-category-${category.name}')),
          findsOneWidget,
        );
      }
      expect(find.text('Add Spending'), findsOneWidget);
    });

    testWidgets("the amount label uses the user's currency", (tester) async {
      await open(tester, currency: 'USD');
      expect(find.text(r'Amount ($)'), findsOneWidget);
    });

    testWidgets('the date defaults to now', (tester) async {
      await open(tester);
      expect(find.text('15 Mar 2026'), findsOneWidget);
    });

    testWidgets('the sheet is 85% of the screen and pads for the keyboard', (
      tester,
    ) async {
      await open(tester);
      expect(
        tester.getSize(find.byType(TransactionFormSheet)).height,
        moreOrLessEquals(873 * 0.85),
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
      await tester.enterText(field('transaction-amount'), '5000');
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
      await tester.enterText(field('transaction-amount'), '12.345');
      await tester.pump();
      expect(find.text('Use at most 2 decimal places'), findsNothing);
    });
  });

  group('result', () {
    testWidgets('adding a spending closes with the new entry', (tester) async {
      final opened = await open(tester);
      await tapKey(tester, 'transaction-category-food');
      await tester.enterText(field('transaction-amount'), '1500.5');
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
      await tester.enterText(field('transaction-amount'), '200');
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
      expect(find.text('Edit Income'), findsOneWidget);
      expect(find.text('1500'), findsOneWidget);
      expect(find.text('March'), findsOneWidget);
      expect(find.text('1 Mar 2026'), findsOneWidget);

      await tester.enterText(field('transaction-amount'), '2000.25');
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
      expect(find.text('Edit Spending'), findsOneWidget);
      expect(find.text('12.5'), findsOneWidget);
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
