import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart' show LinearProgressIndicator;
import 'package:flutter_test/flutter_test.dart';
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
            height: 175,
            now: now,
            onTap: onTap,
          ),
        ),
      ),
    );
  }

  double barValue(WidgetTester tester) =>
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value!;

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
    expect(find.text('Rs. 1,000'), findsOneWidget);
    expect(find.text('Due 12 Mar 2027 · 143 days left'), findsOneWidget);
    expect(find.byKey(const ValueKey('savings-card-completed')), findsNothing);
    expect(barValue(tester), 0.25);
  });

  testWidgets('a past deadline shows Overdue in red', (tester) async {
    await pumpCard(tester, deadline: DateTime(2026, 9, 1));
    expect(find.text('Due 1 Sep 2026 · Overdue'), findsOneWidget);
    final rich = tester.widget<Text>(
      find.byKey(const ValueKey('savings-card-due')),
    );
    final overdue = (rich.textSpan! as TextSpan).children!.single as TextSpan;
    expect(overdue.text, ' · Overdue');
    expect(overdue.style?.color, SavingsCard.overdueColor);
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
    expect(find.text('\$0'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('savings-card-completed')), findsNothing);
  });

  testWidgets('tapping calls onTap', (tester) async {
    var taps = 0;
    await pumpCard(tester, onTap: () => taps++);
    await tester.tap(find.byType(SavingsCard));
    expect(taps, 1);
  });
}
