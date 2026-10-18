// On-device add / edit / delete of a spending and an income against the
// local Supabase stack, checking that Home's totals and lists follow.
//
//   flutter test integration_test/transactions_flow_test.dart -d <device> \
//     --dart-define-from-file=env/local.android.json
//
// Uses second@wisefox.test (so the demo user's seeded totals stay intact)
// and deletes everything it creates.
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_form_sheet.dart';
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

Future<void> tapKey(WidgetTester tester, String key) async {
  await tapWhenSteady(tester, find.byKey(ValueKey(key)));
}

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

  testWidgets('add, edit and delete a spending and an income', (tester) async {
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
    await tester.enterText(fields.at(0), 'second@wisefox.test');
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
      await tester.tap(find.text('Retry'));
      await pumpUntil(tester, balance);
    }

    final client = Supabase.instance.client;
    DashboardBloc bloc() =>
        tester
            .element(find.byType(HomeScreen, skipOffstage: false))
            .read<DashboardBloc>();
    String currency() => bloc().state.user?.currency ?? 'PKR';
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
    final tag = 'IT ${DateTime.now().millisecondsSinceEpoch}';

    try {
      // ---- Spending: add ------------------------------------------------
      await tapTab(tester, 1);
      await pumpUntil(tester, find.byType(MainTransactionsScreen));
      await tester.tap(find.text('Spendings').last);
      await tester.pump(const Duration(milliseconds: 500));
      await tapKey(tester, 'transactions-add');
      await pumpUntil(tester, find.text('Add Spending'));
      await tapKey(tester, 'transaction-category-food');
      await tester.enterText(field('transaction-amount'), '123.45');
      await tester.enterText(field('transaction-description'), '$tag coffee');
      await tapKey(tester, 'transaction-save');
      await confirmSuccess(tester);

      final spendingRow =
          await client
              .from('spendings')
              .select('id, amount')
              .eq('description', '$tag coffee')
              .single();
      final spendingId = spendingRow['id'] as String;
      expect((spendingRow['amount'] as num).toDouble(), 123.45);
      final spendingCard = find.byKey(
        ValueKey('transaction-spending-$spendingId'),
      );
      await pumpUntil(tester, spendingCard);
      expect(
        homeBalance(),
        formatMoney(startBalance - 123.45, currency: currency()),
      );

      // Home's recent spendings shows it right away.
      await tapTab(tester, 0);
      await pumpUntil(tester, find.byType(HomeScreen));
      expect(
        find.byKey(ValueKey('home-spending-$spendingId'), skipOffstage: false),
        findsOneWidget,
      );

      // ---- Spending: edit -----------------------------------------------
      await tapTab(tester, 1);
      await pumpUntil(tester, spendingCard);
      await tester.tap(spendingCard);
      await pumpUntil(tester, find.text('Edit Spending'));
      await tester.enterText(field('transaction-amount'), '200');
      await tapKey(tester, 'transaction-save');
      await confirmSuccess(tester);
      final edited =
          await client
              .from('spendings')
              .select('amount')
              .eq('id', spendingId)
              .single();
      expect((edited['amount'] as num).toDouble(), 200);
      expect(
        homeBalance(),
        formatMoney(startBalance - 200, currency: currency()),
      );

      // ---- Spending: delete (confirmed) ---------------------------------
      await tester.longPress(spendingCard);
      await pumpUntil(tester, find.byType(CupertinoActionSheet));
      await tester.tap(find.text('Delete'));
      await pumpUntil(tester, find.text('Delete this spending?'));
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
      await confirmSuccess(tester);
      expect(
        await client.from('spendings').select('id').eq('id', spendingId),
        isEmpty,
      );
      expect(spendingCard, findsNothing);
      expect(homeBalance(), formatMoney(startBalance, currency: currency()));

      // ---- Income: add, edit, delete ------------------------------------
      await tester.tap(find.text('Income').last);
      await tester.pump(const Duration(milliseconds: 500));
      await tapKey(tester, 'transactions-add');
      await pumpUntil(tester, find.text('Add Income'));
      await tapKey(tester, 'transaction-category-pocketMoney');
      await tester.enterText(field('transaction-amount'), '1000');
      await tester.enterText(field('transaction-description'), '$tag gift');
      await tapKey(tester, 'transaction-save');
      await confirmSuccess(tester);
      final incomeRow =
          await client
              .from('incomes')
              .select('id, type')
              .eq('description', '$tag gift')
              .single();
      final incomeId = incomeRow['id'] as String;
      expect(incomeRow['type'], 'Pocket Money');
      expect(
        homeBalance(),
        formatMoney(startBalance + 1000, currency: currency()),
      );
      // The newest income leads Home's carousel.
      expect(
        find.byKey(ValueKey('home-income-$incomeId'), skipOffstage: false),
        findsOneWidget,
      );

      final incomeCard = find.byKey(ValueKey('transaction-income-$incomeId'));
      await pumpUntil(tester, incomeCard);
      await tester.tap(incomeCard);
      await pumpUntil(tester, find.byType(TransactionFormSheet));
      await tapKey(tester, 'transaction-category-other');
      await tapKey(tester, 'transaction-save');
      await confirmSuccess(tester);
      final editedIncome =
          await client
              .from('incomes')
              .select('type')
              .eq('id', incomeId)
              .single();
      expect(editedIncome['type'], 'Other');

      await tester.longPress(incomeCard);
      await pumpUntil(tester, find.byType(CupertinoActionSheet));
      await tester.tap(find.text('Delete'));
      await pumpUntil(tester, find.text('Delete this income?'));
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
      await confirmSuccess(tester);
      expect(
        await client.from('incomes').select('id').eq('id', incomeId),
        isEmpty,
      );
      expect(homeBalance(), formatMoney(startBalance, currency: currency()));
    } finally {
      // Leave no test rows behind, even after a failure.
      await client.from('spendings').delete().like('description', '$tag%');
      await client.from('incomes').delete().like('description', '$tag%');
      await client.auth.signOut();
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
