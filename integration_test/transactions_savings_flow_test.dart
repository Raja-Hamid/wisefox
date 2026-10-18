// On-device check of Phase 4 as the demo user against the local Supabase
// stack: an income is added, edited and deleted while Home's balance and
// carousel follow; a spending is added; a savings goal gets Add money and
// Withdraw, rejects an overdraw in the form and on the server, and its
// contributions land in `saving_contributions`.
//
//   supabase db reset
//   flutter test integration_test/transactions_savings_flow_test.dart \
//     -d <device> --dart-define-from-file=env/local.android.json
//   supabase db reset   # contributions are append-only for clients
//
// Income and spending rows are removed at the end; the two contributions
// (and the goal's saved amount) stay until the next `supabase db reset`.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show LinearProgressIndicator;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/saving_detail_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/contribution_sheet.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/main.dart' as app;

import 'helpers.dart';

/// The seeded "Flutter course" goal: 60,000 target, 30,000 saved.
const _goalId = '00000000-0000-4000-9000-000000000003';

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

Future<void> tapKey(WidgetTester tester, String key) async {
  await tapWhenSteady(tester, find.byKey(ValueKey(key)));
}

/// Waits for the shell's result dialog titled [title] and closes it.
Future<void> confirmDialog(
  WidgetTester tester, {
  String title = 'Success',
}) async {
  final ok = find.widgetWithText(CupertinoDialogAction, 'OK');
  await pumpUntil(tester, ok);
  expect(find.text(title), findsOneWidget);
  await tester.tap(ok);
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('demo: income add/edit/delete, spending, contribute and '
      'withdraw on a goal', (tester) async {
    // Overflow reports from the Statistics tab's mock charts (Phase 5).
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);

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
      // PGRST303 right after sign-in on the local stack; retry once.
      await tester.tap(find.text('Retry'));
      await pumpUntil(tester, balance);
    }

    final client = Supabase.instance.client;
    DashboardBloc bloc() =>
        tester
            .element(find.byType(HomeScreen, skipOffstage: false))
            .read<DashboardBloc>();
    String currency() => bloc().state.user?.currency ?? 'PKR';
    String money(double v) => formatMoney(v, currency: currency());
    String homeBalance() =>
        tester
            .widget<Text>(
              find.byKey(
                const ValueKey('home-total-balance'),
                skipOffstage: false,
              ),
            )
            .data!;
    final startBalance = bloc().state.totalBalance;
    expect(homeBalance(), money(startBalance));
    final tag = 'IT ${DateTime.now().millisecondsSinceEpoch}';

    try {
      // ---- Income: add 1234 ---------------------------------------------
      await tapTab(tester, 1);
      await pumpUntil(tester, find.byType(MainTransactionsScreen));
      await tester.tap(find.text('Income').last);
      await tester.pump(const Duration(milliseconds: 500));
      await tapKey(tester, 'transactions-add');
      await pumpUntil(tester, find.text('Add Income'));
      await tapKey(tester, 'transaction-category-salary');
      await tester.enterText(field('transaction-amount'), '1234');
      await tester.enterText(field('transaction-description'), '$tag bonus');
      await tapKey(tester, 'transaction-save');
      await confirmDialog(tester);

      final incomeRow =
          await client
              .from('incomes')
              .select('id, amount, type')
              .eq('description', '$tag bonus')
              .single();
      final incomeId = incomeRow['id'] as String;
      expect((incomeRow['amount'] as num).toDouble(), 1234);
      expect(incomeRow['type'], 'Salary');
      expect(homeBalance(), money(startBalance + 1234));

      // Home: the balance went up by 1234 and the income leads the carousel.
      await tapTab(tester, 0);
      await pumpUntil(tester, find.byType(HomeScreen));
      final homeIncome = find.byKey(
        ValueKey('home-income-$incomeId'),
        skipOffstage: false,
      );
      expect(homeIncome, findsOneWidget);
      expect(
        find.descendant(
          of: homeIncome,
          matching: find.text(money(1234), skipOffstage: false),
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      expect(homeBalance(), money(startBalance + 1234));

      // ---- Income: edit to 2000 -----------------------------------------
      await tapTab(tester, 1);
      final incomeCard = find.byKey(ValueKey('transaction-income-$incomeId'));
      await pumpUntil(tester, incomeCard);
      await tester.tap(incomeCard);
      await pumpUntil(tester, find.text('Edit Income'));
      await tester.enterText(field('transaction-amount'), '2000');
      await tapKey(tester, 'transaction-save');
      await confirmDialog(tester);
      final editedIncome =
          await client
              .from('incomes')
              .select('amount')
              .eq('id', incomeId)
              .single();
      expect((editedIncome['amount'] as num).toDouble(), 2000);
      expect(homeBalance(), money(startBalance + 2000));
      expect(
        find.descendant(
          of: homeIncome,
          matching: find.text(money(2000), skipOffstage: false),
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      // ---- Income: delete (confirmed) -----------------------------------
      await tester.longPress(incomeCard);
      await pumpUntil(tester, find.byType(CupertinoActionSheet));
      await tester.tap(find.text('Delete'));
      await pumpUntil(tester, find.text('Delete this income?'));
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
      await confirmDialog(tester);
      expect(
        await client.from('incomes').select('id').eq('id', incomeId),
        isEmpty,
      );
      expect(incomeCard, findsNothing);
      expect(homeIncome, findsNothing);
      expect(homeBalance(), money(startBalance));

      // ---- Spending: add ------------------------------------------------
      await tester.tap(find.text('Spendings').last);
      await tester.pump(const Duration(milliseconds: 500));
      await tapKey(tester, 'transactions-add');
      await pumpUntil(tester, find.text('Add Spending'));
      await tapKey(tester, 'transaction-category-food');
      await tester.enterText(field('transaction-amount'), '250');
      await tester.enterText(field('transaction-description'), '$tag lunch');
      await tapKey(tester, 'transaction-save');
      await confirmDialog(tester);
      final spendingRow =
          await client
              .from('spendings')
              .select('id, amount')
              .eq('description', '$tag lunch')
              .single();
      final spendingId = spendingRow['id'] as String;
      expect((spendingRow['amount'] as num).toDouble(), 250);
      await pumpUntil(
        tester,
        find.byKey(ValueKey('transaction-spending-$spendingId')),
      );
      expect(homeBalance(), money(startBalance - 250));
      expect(
        find.byKey(ValueKey('home-spending-$spendingId'), skipOffstage: false),
        findsOneWidget,
      );

      // ---- Savings goal: Add money 1000 ---------------------------------
      await tapTab(tester, 3);
      await pumpUntil(tester, find.text('My Active Savings'));
      await tapKey(tester, 'savings-goal-$_goalId');
      await pumpUntil(tester, find.byType(SavingDetailScreen));
      final saved = find.byKey(const ValueKey('saving-detail-saved'));
      await pumpUntil(tester, saved);
      expect(tester.widget<Text>(saved).data, money(30000));
      double progress() =>
          tester
              .widget<LinearProgressIndicator>(
                find.byKey(const ValueKey('saving-detail-progress')),
              )
              .value!;
      expect(progress(), closeTo(0.5, 1e-9));
      // The seeded history has loaded.
      await pumpUntil(tester, find.text('Opening deposit'));

      await tapKey(tester, 'saving-add-money');
      await pumpUntil(tester, find.byType(ContributionSheet));
      await tester.enterText(field('contribution-amount'), '1000');
      await tester.enterText(field('contribution-note'), '$tag deposit');
      await tapKey(tester, 'contribution-save');
      await confirmDialog(tester);
      expect(tester.widget<Text>(saved).data, money(31000));
      expect(progress(), closeTo(31000 / 60000, 1e-9));
      await pumpUntil(tester, find.text('$tag deposit'));

      // ---- Withdraw 500 -------------------------------------------------
      await tapKey(tester, 'saving-withdraw');
      await pumpUntil(tester, find.byType(ContributionSheet));
      await tester.enterText(field('contribution-amount'), '500');
      await tester.enterText(field('contribution-note'), '$tag withdrawal');
      await tapKey(tester, 'contribution-save');
      await confirmDialog(tester);
      expect(tester.widget<Text>(saved).data, money(30500));
      expect(progress(), closeTo(30500 / 60000, 1e-9));
      await pumpUntil(tester, find.text('$tag withdrawal'));

      // The two contributions are rows in saving_contributions, and the
      // goal's saved amount moved with them.
      final contributions = await client
          .from('saving_contributions')
          .select('amount, note')
          .eq('saving_id', _goalId)
          .like('note', '$tag%')
          .order('date', ascending: true);
      expect(
        contributions.map((r) => (r['amount'] as num).toDouble()).toList(),
        [1000, -500],
      );
      final goalRow =
          await client
              .from('savings')
              .select('saved_amount')
              .eq('id', _goalId)
              .single();
      expect((goalRow['saved_amount'] as num).toDouble(), 30500);

      // ---- Overdraw: the form refuses it --------------------------------
      await tapKey(tester, 'saving-withdraw');
      await pumpUntil(tester, find.byType(ContributionSheet));
      await tester.enterText(field('contribution-amount'), '40000');
      await tapKey(tester, 'contribution-save');
      await pumpUntil(
        tester,
        find.text('You can withdraw at most ${money(30500)}'),
      );
      expect(find.byType(ContributionSheet), findsOneWidget);
      Navigator.of(tester.element(find.byType(ContributionSheet))).pop();
      await tester.pump(const Duration(milliseconds: 600));

      // ---- Overdraw: the server refuses it too (a stale screen) ---------
      bloc().add(
        SavingContributed(
          savingId: _goalId,
          amount: -40000,
          date: DateTime.now(),
          note: '$tag overdraw',
        ),
      );
      final overdrawError = find.textContaining('exceeds the saved amount');
      await pumpUntil(tester, overdrawError);
      expect(find.textContaining('Instance of'), findsNothing);
      await confirmDialog(tester, title: 'Error');
      expect(tester.widget<Text>(saved).data, money(30500));
      expect(
        await client
            .from('saving_contributions')
            .select('id')
            .eq('note', '$tag overdraw'),
        isEmpty,
      );
    } finally {
      // Incomes and spendings can be removed; contributions are append-only
      // for clients (run `supabase db reset` afterwards).
      await client.from('spendings').delete().like('description', '$tag%');
      await client.from('incomes').delete().like('description', '$tag%');
      await client.auth.signOut();
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
