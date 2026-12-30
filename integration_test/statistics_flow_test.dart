// On-device Statistics flow against the local Supabase stack: Home's chart
// "See all" landing on this week with the same total, the period stepper
// and "Back to this month", the running month compared with the same days
// of the previous one, the year view, the category breakdown, and a
// spending added on the Transactions tab showing up in the current
// period's total.
//
//   flutter test integration_test/statistics_flow_test.dart -d <device> \
//     --dart-define-from-file=env/local.android.json
//
// Uses demo@wisefox.test. Run `supabase db reset` before and after; the
// spending it adds is deleted again, even on failure.
import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/statistics_screen.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/main.dart' as app;

import 'helpers.dart';

Future<void> tapTab(WidgetTester tester, int index) async {
  final bar = tester.getRect(find.byType(CupertinoTabBar));
  final slot = bar.width / 4;
  await tester.tapAt(Offset(bar.left + slot * (index + 0.5), bar.center.dy));
  await tester.pump(const Duration(milliseconds: 500));
}

Finder field(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(CupertinoTextField),
);

/// Finds [key] inside the Statistics screen (Home's chart shares some keys
/// and sits offstage in its own tab).
Finder inStats(String key) => find.descendant(
  of: find.byType(StatisticsScreen),
  matching: find.byKey(ValueKey(key)),
);

final statsScrollable = find.descendant(
  of: find.byKey(const ValueKey('stats-scroll')),
  matching: find.byType(Scrollable),
);

/// Waits for the shell's Success dialog and closes it.
Future<void> confirmSuccess(WidgetTester tester) async {
  final ok = find.widgetWithText(CupertinoDialogAction, 'OK');
  await pumpUntil(tester, ok);
  expect(find.text('Success'), findsOneWidget);
  await tester.tap(ok);
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('step periods, switch to year, follow a new spending', (
    tester,
  ) async {
    app.main();
    await pumpUntil(
      tester,
      find.byWidgetPredicate(
        (w) => w is OnboardingScreens || w is SignInScreen || w is HomeScreen,
      ),
    );
    if (find.byType(HomeScreen).evaluate().isNotEmpty) {
      await Supabase.instance.client.auth.signOut();
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    if (find.byType(OnboardingScreens).evaluate().isNotEmpty) {
      await tester.tap(find.text('Skip'));
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    await tester.pump(const Duration(milliseconds: 600));

    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'demo@wisefox.test');
    await tester.enterText(fields.at(1), 'password123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final balance = find.byKey(const ValueKey('home-total-balance'));
    await pumpUntil(
      tester,
      find.byWidgetPredicate(
        (w) =>
            w.key == const ValueKey('home-total-balance') ||
            (w is Text && w.data == 'Retry'),
      ),
    );
    if (balance.evaluate().isEmpty) {
      // PGRST303 right after sign-in on the local stack: retry once.
      await tester.tap(find.text('Retry'));
      await pumpUntil(tester, balance);
    }

    final client = Supabase.instance.client;
    String currency() =>
        tester
            .element(find.byType(HomeScreen, skipOffstage: false))
            .read<DashboardBloc>()
            .state
            .user
            ?.currency ??
        'PKR';
    String text(Finder f) => tester.widget<Text>(f).data!;
    final now = DateTime.now();
    final month = StatsPeriod.containing(StatsPeriodKind.month, now);
    final tag = 'IT stats ${now.millisecondsSinceEpoch}';

    try {
      // ---- Home's chart "See all" opens this week, with the same total ---
      final week = StatsPeriod.containing(StatsPeriodKind.week, now);
      final homeTotal = find.descendant(
        of: find.byKey(const ValueKey('home-expense-chart')),
        matching: find.byKey(const ValueKey('expense-chart-total')),
      );
      final seeAll = find.byKey(const ValueKey('home-chart-see-all'));
      await tester.scrollUntilVisible(
        seeAll,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final homeWeekTotal = text(homeTotal);
      await tester.tap(seeAll);
      await tester.pump(const Duration(milliseconds: 500));
      final label = inStats('stats-period-label');
      await pumpUntil(tester, label);
      expect(text(label), week.label);
      expect(text(inStats('expense-chart-total')), homeWeekTotal);

      // ---- Month view and the stepper ------------------------------------
      await tester.tap(inStats('stats-period-month'));
      await tester.pumpAndSettle();
      expect(text(label), month.label);
      // The running month is compared with the same days of the last one.
      final state =
          tester
              .element(find.byType(HomeScreen, skipOffstage: false))
              .read<DashboardBloc>()
              .state;
      final summary = summarize(
        state.incomes,
        state.spendings,
        month,
        now: DateTime.now(),
      );
      expect(
        text(
          find.descendant(
            of: inStats('stats-spending-change'),
            matching: find.byType(Text),
          ),
        ),
        contains(summary.comparedLabel),
      );
      CupertinoButton next() =>
          tester.widget<CupertinoButton>(inStats('stats-next'));
      expect(next().onPressed, isNull, reason: 'no stepping past today');

      await tester.tap(inStats('stats-prev'));
      await tester.pumpAndSettle();
      expect(text(label), month.previous.label);
      expect(next().onPressed, isNotNull);
      await tester.tap(inStats('stats-next'));
      await tester.pumpAndSettle();
      expect(text(label), month.label);
      expect(next().onPressed, isNull);

      // Two back, then "Back to this month" in one tap.
      await tester.tap(inStats('stats-prev'));
      await tester.pumpAndSettle();
      await tester.tap(inStats('stats-prev'));
      await tester.pumpAndSettle();
      expect(text(label), month.previous.previous.label);
      await tester.tap(inStats('stats-current'));
      await tester.pumpAndSettle();
      expect(text(label), month.label);
      expect(inStats('stats-current'), findsNothing);

      // ---- Year view -----------------------------------------------------
      await tester.tap(inStats('stats-period-year'));
      await tester.pumpAndSettle();
      expect(text(label), '${now.year}');
      final chart = tester.widget<BarChart>(inStats('expense-chart'));
      expect(chart.data.barGroups, hasLength(12));

      // Food is the seed's most common category.
      final food = inStats('category-share-food');
      await tester.scrollUntilVisible(food, 200, scrollable: statsScrollable);
      expect(food, findsOneWidget);
      expect(
        find.descendant(of: food, matching: find.text('Food')),
        findsOneWidget,
      );

      // ---- The year's spending total before and after a new spending -----
      // Back to the top (the stepper sits above the Overview).
      await tester.scrollUntilVisible(label, -300, scrollable: statsScrollable);
      final yearRows = await client
          .from('spendings')
          .select('amount')
          .gte('date', DateTime(now.year).toUtc().toIso8601String())
          .lt('date', DateTime(now.year + 1).toUtc().toIso8601String());
      final yearSpent = yearRows.fold<double>(
        0,
        (t, r) => t + (r['amount'] as num).toDouble(),
      );
      expect(
        text(inStats('stats-spending')),
        formatMoney(yearSpent, currency: currency()),
      );

      await tapTab(tester, 1);
      await pumpUntil(tester, find.byType(MainTransactionsScreen));
      await tester.tap(find.text('Spendings').last);
      await tester.pump(const Duration(milliseconds: 500));
      await tapWhenSteady(
        tester,
        find.byKey(const ValueKey('transactions-add')),
      );
      await pumpUntil(tester, find.text('Add Spending'));
      await tapWhenSteady(
        tester,
        find.byKey(const ValueKey('transaction-category-food')),
      );
      await tester.enterText(field('transaction-amount'), '321.50');
      await tester.enterText(field('transaction-description'), '$tag lunch');
      await tapWhenSteady(
        tester,
        find.byKey(const ValueKey('transaction-save')),
      );
      await confirmSuccess(tester);
      final row =
          await client
              .from('spendings')
              .select('id')
              .eq('description', '$tag lunch')
              .single();
      final card = find.byKey(ValueKey('transaction-spending-${row['id']}'));
      await pumpUntil(tester, card);

      // Statistics kept the year view and counts the new spending.
      await tapTab(tester, 2);
      await pumpUntil(tester, inStats('stats-spending'));
      expect(text(label), '${now.year}');
      expect(
        text(inStats('stats-spending')),
        formatMoney(yearSpent + 321.5, currency: currency()),
      );
      // So does the month it was added in.
      await tapWhenSteady(tester, inStats('stats-period-month'));
      await tester.pumpAndSettle();
      expect(text(label), month.label);
      final monthRows = await client
          .from('spendings')
          .select('amount')
          .gte('date', month.start.toUtc().toIso8601String())
          .lt('date', month.end.toUtc().toIso8601String());
      final monthSpent = monthRows.fold<double>(
        0,
        (t, r) => t + (r['amount'] as num).toDouble(),
      );
      expect(
        text(inStats('stats-spending')),
        formatMoney(monthSpent, currency: currency()),
      );

      // Delete it on the Transactions tab; the total drops back.
      await tapTab(tester, 1);
      await pumpUntil(tester, card);
      await tester.longPress(card);
      await pumpUntil(tester, find.byType(CupertinoActionSheet));
      await tester.tap(find.text('Delete'));
      await pumpUntil(tester, find.text('Delete this spending?'));
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
      await confirmSuccess(tester);
      await tapTab(tester, 2);
      await pumpUntil(tester, inStats('stats-spending'));
      expect(
        text(inStats('stats-spending')),
        formatMoney(monthSpent - 321.5, currency: currency()),
      );
    } finally {
      await client.from('spendings').delete().like('description', '$tag%');
      await client.auth.signOut();
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
