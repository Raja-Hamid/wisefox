import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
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

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('contribution-save')));
    await tester.pumpAndSettle();
  }

  testWidgets('closes with amount, date (now) and trimmed note', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Add money'), findsNWidgets(2));
    expect(find.text('18 Oct 2026'), findsOneWidget);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '250.50');
    await tester.enterText(fieldTitled('Note (optional)'), '  Bonus  ');
    await save(tester);
    expect(result, ContributionEntry(amount: 250.5, date: now, note: 'Bonus'));
  });

  testWidgets('an empty note closes as null', (tester) async {
    await open(tester);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '10');
    await save(tester);
    expect(result?.note, isNull);
  });

  testWidgets('a deposit above what is left is rejected', (tester) async {
    await open(tester, max: 300);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '301');
    await save(tester);
    expect(find.text('Only Rs. 300 is left to reach the goal'), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('a withdrawal above the saved amount is rejected', (
    tester,
  ) async {
    await open(tester, isWithdrawal: true, max: 120);
    expect(find.text('Withdraw'), findsNWidgets(2));
    await tester.enterText(fieldTitled('Amount (Rs.)'), '500');
    await save(tester);
    expect(find.text('You can withdraw at most Rs. 120'), findsOneWidget);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '120');
    await save(tester);
    expect(result?.amount, 120);
  });

  testWidgets('empty, negative and 3-decimal amounts are rejected', (
    tester,
  ) async {
    await open(tester);
    await save(tester);
    expect(find.text('Amount is required'), findsOneWidget);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '-5');
    await save(tester);
    expect(find.text('Amount is required'), findsNothing);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '1.234');
    await save(tester);
    expect(find.text('Use at most 2 decimal places'), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('Done on the date picker without scrolling keeps today', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(fieldTitled('Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('date-picker-done')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '10');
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
    await tester.enterText(fieldTitled('Amount (Rs.)'), '50.20');
    await save(tester);
    expect(find.textContaining('is left to reach the goal'), findsNothing);
    expect(result?.amount, 50.2);
  });

  testWidgets('a decimal comma is read as a point', (tester) async {
    await open(tester);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '12,5');
    await save(tester);
    expect(find.text('Please enter a valid amount'), findsNothing);
    expect(result?.amount, 12.5);
  });

  testWidgets('a grouped amount (2,500) is read as 2500', (tester) async {
    await open(tester, max: 5000);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '2,500');
    await save(tester);
    expect(result?.amount, 2500);
  });

  testWidgets('after a failed save, a corrected amount clears its error', (
    tester,
  ) async {
    await open(tester, isWithdrawal: true, max: 120);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '500');
    await save(tester);
    expect(find.text('You can withdraw at most Rs. 120'), findsOneWidget);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '100');
    await tester.pump();
    expect(find.text('You can withdraw at most Rs. 120'), findsNothing);
    expect(closed, isFalse);
  });

  testWidgets('before any save, typing shows no errors', (tester) async {
    await open(tester);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '-5');
    await tester.pump();
    expect(find.text('Amount must be greater than 0'), findsNothing);
  });
}
