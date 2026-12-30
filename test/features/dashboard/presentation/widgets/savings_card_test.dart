import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_card.dart';

import '../../../../helpers/pump_app.dart';
import '../savings_test_helpers.dart';

void main() {
  final now = DateTime(2026, 10, 20, 15);

  Future<void> pumpCard(
    WidgetTester tester, {
    double saved = 250,
    double total = 1000,
    DateTime? deadline,
    String currency = 'PKR',
    VoidCallback? onTap,
  }) async {
    usePhoneSurface(tester);
    await tester.pumpApp(
      CupertinoPageScaffold(
        child: Center(
          child: SavingsCard(
            description: 'Laptop',
            category: SavingsCategory.electronicGadget,
            totalAmount: total,
            savedAmount: saved,
            deadline: deadline ?? DateTime(2027, 3, 12),
            currency: currency,
            now: now,
            onTap: onTap,
          ),
        ),
      ),
    );
  }

  double barValue(WidgetTester tester) =>
      tester.widget<AuroraProgressBar>(find.byType(AuroraProgressBar)).value;

  test('plainAmount is the amount without its symbol', () {
    expect(plainAmount(300000), '300,000');
    expect(plainAmount(1500.5, signed: true), '+1,500.50');
    expect(plainAmount(-250, signed: true), '-250');
  });

  group('labels', () {
    test('days left counts calendar days', () {
      expect(SavingsCard.daysLeft(DateTime(2027, 3, 12), now), 143);
      expect(
        SavingsCard.remainingLabel(DateTime(2026, 10, 21), now),
        '1 day left',
      );
      expect(
        SavingsCard.remainingLabel(DateTime(2026, 10, 20), now),
        'Due today',
      );
      expect(
        SavingsCard.remainingLabel(DateTime(2026, 10, 19), now),
        'Overdue',
      );
    });

    test('completed needs a positive total that is reached', () {
      expect(SavingsCard.isCompletedOf(0, 0), isFalse);
      expect(SavingsCard.isCompletedOf(999, 1000), isFalse);
      expect(SavingsCard.isCompletedOf(1000, 1000), isTrue);
    });
  });

  testWidgets('shows formatted amounts, the due date and days left', (
    tester,
  ) async {
    await pumpCard(tester);
    expect(find.text('Rs. 250'), findsOneWidget);
    expect(find.text('of 1,000'), findsOneWidget);
    expect(find.text('by 12 Mar 2027, 143 days left'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.byKey(const ValueKey('savings-card-completed')), findsNothing);
    expect(barValue(tester), 0.25);
  });

  testWidgets('a past deadline shows Overdue in red', (tester) async {
    await pumpCard(tester, deadline: DateTime(2026, 9, 1));
    expect(find.text('Overdue since 1 Sep 2026'), findsOneWidget);
    final due = tester.widget<Text>(
      find.byKey(const ValueKey('savings-card-due')),
    );
    expect(due.style?.color, SavingsCard.overdueColor);
  });

  testWidgets('a deadline today says so', (tester) async {
    await pumpCard(tester, deadline: DateTime(2026, 10, 20));
    expect(find.text('by 20 Oct 2026, due today'), findsOneWidget);
  });

  testWidgets('a reached goal shows the Completed badge, not Overdue', (
    tester,
  ) async {
    await pumpCard(tester, saved: 1000, deadline: DateTime(2026, 9, 1));
    expect(
      find.byKey(const ValueKey('savings-card-completed')),
      findsOneWidget,
    );
    expect(find.text('Completed'), findsOneWidget);
    expect(find.textContaining('Overdue'), findsNothing);
    expect(barValue(tester), 1);
  });

  testWidgets('a zero total gives an empty bar', (tester) async {
    await pumpCard(tester, saved: 0, total: 0, currency: 'USD');
    expect(barValue(tester), 0);
    expect(find.text('\$0'), findsOneWidget);
    expect(find.text('of 0'), findsOneWidget);
    expect(find.byKey(const ValueKey('savings-card-completed')), findsNothing);
  });

  testWidgets('tapping calls onTap', (tester) async {
    var taps = 0;
    await pumpCard(tester, onTap: () => taps++);
    await tester.tap(find.byType(SavingsCard));
    expect(taps, 1);
  });
}
