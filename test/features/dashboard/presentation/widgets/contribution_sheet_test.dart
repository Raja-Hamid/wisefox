import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/amount_entry.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/contribution_sheet.dart';

import '../../../../helpers/pump_app.dart';
import '../savings_test_helpers.dart';

void main() {
  final now = DateTime(2026, 10, 18, 9, 30);

  late ContributionEntry? result;
  late bool closed;

  Future<void> open(
    WidgetTester tester, {
    bool isWithdrawal = false,
    double max = 1000,
  }) async {
    usePhoneSurface(tester);
    result = null;
    closed = false;
    await tester.pumpApp(
      OpenerPage(
        onOpen: (context) async {
          result = await showCupertinoModalPopup<ContributionEntry>(
            context: context,
            builder:
                (_) => CupertinoPopupSurface(
                  child: ContributionSheet(
                    isWithdrawal: isWithdrawal,
                    maxAmount: max,
                    clock: () => now,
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

  /// Clears the amount and types [amount] on the number pad.
  Future<void> typeAmount(WidgetTester tester, String amount) async {
    await tester.longPress(find.byKey(const ValueKey('keypad-delete')));
    for (final c in amount.split('')) {
      await tester.tap(find.byKey(ValueKey('keypad-${c == '.' ? 'dot' : c}')));
    }
    await tester.pump();
  }

  /// Sets the amount past the number pad, which can't type invalid ones.
  Future<void> setAmount(WidgetTester tester, String amount) async {
    tester.widget<AmountDisplay>(find.byType(AmountDisplay)).controller.text =
        amount;
    await tester.pump();
  }

  final note = find.descendant(
    of: find.byKey(const ValueKey('contribution-note')),
    matching: find.byType(CupertinoTextField),
  );

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('contribution-save')));
    await tester.pumpAndSettle();
  }

  testWidgets('closes with amount, date (now) and trimmed note', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Add money'), findsNWidgets(2));
    expect(find.text('Today'), findsOneWidget);
    await typeAmount(tester, '250.50');
    await tester.enterText(note, '  Bonus  ');
    await save(tester);
    expect(result, ContributionEntry(amount: 250.5, date: now, note: 'Bonus'));
  });

  testWidgets('an empty note closes as null', (tester) async {
    await open(tester);
    await typeAmount(tester, '10');
    await save(tester);
    expect(result?.note, isNull);
  });

  testWidgets('a deposit above what is left is rejected', (tester) async {
    await open(tester, max: 300);
    await typeAmount(tester, '301');
    await save(tester);
    expect(find.text('Only Rs. 300 is left to reach the goal'), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('a withdrawal above the saved amount is rejected', (
    tester,
  ) async {
    await open(tester, isWithdrawal: true, max: 120);
    expect(find.text('Withdraw'), findsNWidgets(2));
    await typeAmount(tester, '500');
    await save(tester);
    expect(find.text('You can withdraw at most Rs. 120'), findsOneWidget);
    await typeAmount(tester, '120');
    await save(tester);
    expect(result?.amount, 120);
  });

  testWidgets('empty, negative and 3-decimal amounts are rejected', (
    tester,
  ) async {
    await open(tester);
    await save(tester);
    expect(find.text('Amount is required'), findsOneWidget);
    await setAmount(tester, '-5');
    await save(tester);
    expect(find.text('Amount is required'), findsNothing);
    expect(closed, isFalse);
    await setAmount(tester, '1.234');
    await save(tester);
    expect(find.text('Use at most 2 decimal places'), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('Done on the date picker without scrolling keeps today', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('contribution-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('date-picker-done')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await typeAmount(tester, '10');
    await save(tester);
    expect(result?.date, now);
  });

  test('exceedsMax compares in whole cents', () {
    expect(ContributionSheet.exceedsMax(50.2, 150.7 - 100.5), isFalse);
    expect(ContributionSheet.exceedsMax(0.2, 1000.3 - 1000.1), isFalse);
    expect(ContributionSheet.exceedsMax(50.21, 150.7 - 100.5), isTrue);
    expect(ContributionSheet.exceedsMax(120, 120), isFalse);
  });

  testWidgets('the exact remainder is accepted despite float error', (
    tester,
  ) async {
    await open(tester, max: 150.7 - 100.5);
    expect(find.text('Left to reach the goal: Rs. 50.20'), findsOneWidget);
    await typeAmount(tester, '50.20');
    await save(tester);
    expect(find.textContaining('is left to reach the goal'), findsNothing);
    expect(result?.amount, 50.2);
  });

  testWidgets('the number pad stops at two decimals and groups thousands', (
    tester,
  ) async {
    await open(tester, max: 5000);
    await typeAmount(tester, '2500.759');
    expect(find.text('2,500.75'), findsOneWidget);
    await save(tester);
    expect(result?.amount, 2500.75);
  });

  testWidgets('after a failed save, a corrected amount clears its error', (
    tester,
  ) async {
    await open(tester, isWithdrawal: true, max: 120);
    await typeAmount(tester, '500');
    await save(tester);
    expect(find.text('You can withdraw at most Rs. 120'), findsOneWidget);
    await typeAmount(tester, '100');
    await tester.pump();
    expect(find.text('You can withdraw at most Rs. 120'), findsNothing);
    expect(closed, isFalse);
  });

  testWidgets('before any save, typing shows no errors', (tester) async {
    await open(tester);
    await setAmount(tester, '-5');
    await tester.pump();
    expect(find.text('Amount must be greater than 0'), findsNothing);
  });

  testWidgets('an earlier day closes as local midnight of that day', (
    tester,
  ) async {
    await open(tester);
    await typeAmount(tester, '10');
    await tester.tap(find.byKey(const ValueKey('contribution-date')));
    await tester.pumpAndSettle();
    tester
        .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
        .onDateTimeChanged(DateTime(2026, 10, 2, 15));
    await tester.tap(find.byKey(const ValueKey('date-picker-done')));
    await tester.pumpAndSettle();
    expect(find.text('2 Oct 2026'), findsOneWidget);
    await save(tester);
    expect(result?.date, DateTime(2026, 10, 2));
  });

  testWidgets('a note over the limit is rejected', (tester) async {
    await open(tester);
    await typeAmount(tester, '10');
    await tester.enterText(note, 'x' * (Validators.maxDescriptionLength + 1));
    await save(tester);
    expect(find.textContaining('Note must be at most'), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('the number pad gives way to the keyboard for the note, and '
      'comes back when the amount needs fixing', (tester) async {
    await open(tester);
    expect(find.byType(AmountKeypad), findsOneWidget);
    await tester.tap(note);
    await tester.pumpAndSettle();
    expect(find.byType(AmountKeypad), findsNothing);
    await save(tester);
    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(find.text('Amount is required'), findsOneWidget);
  });
}
