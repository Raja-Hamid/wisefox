// End-to-end session flow on a device against the local Supabase stack.
//
//   flutter test integration_test/session_flow_test.dart -d <device> \
//     --dart-define-from-file=env/local.android.json
//
// Run `supabase db reset` first so the demo user has its seeded data.
import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/common/widgets/glass_tab_bar.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/core/utilities/parse.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/statistics_screen.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/main.dart' as app;

import 'helpers.dart';

Future<void> tapTab(WidgetTester tester, int index) async {
  await tester.tap(find.byKey(ValueKey('tab-$index')));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign in, see own data, switch tabs, sign out', (tester) async {
    app.main();
    await pumpUntil(
      tester,
      find.byWidgetPredicate(
        (w) => w is OnboardingScreens || w is SignInScreen || w is HomeScreen,
      ),
    );

    // A session restored from an earlier run: sign out first.
    if (find.byType(HomeScreen).evaluate().isNotEmpty) {
      await Supabase.instance.client.auth.signOut();
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    if (find.byType(OnboardingScreens).evaluate().isNotEmpty) {
      // On a fresh install this page is still sliding in.
      await tapWhenSteady(tester, find.text('Skip'));
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    await tester.pump(const Duration(milliseconds: 600));

    // Sign in.
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'demo@wisefox.test');
    await tester.enterText(fields.at(1), 'password123');
    // The password field's done key submits the form (no button tap: the
    // loading dialog would cover it).
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final nameOrRetry = find.byWidgetPredicate(
      (w) => w is Text && (w.data == 'Demo Fox' || w.data == 'Retry'),
    );
    await pumpUntil(tester, nameOrRetry);
    if (find.text('Demo Fox').evaluate().isEmpty) {
      // The local PostgREST can reject a token in the first second after it
      // was issued (PGRST303 "JWT issued at future"). Home shows the error
      // inline with Retry; use it once.
      await tester.tap(find.text('Retry'));
      await pumpUntil(tester, find.text('Demo Fox'));
    }

    // The gate replaced everything: no route to swipe back to.
    expect(
      tester.state<NavigatorState>(find.byType(Navigator).first).canPop(),
      isFalse,
    );

    // Home shows the seeded balance (all-time income minus spending).
    final client = Supabase.instance.client;
    final incomes = await client.from('incomes').select('amount');
    final spendings = await client.from('spendings').select('amount');
    double sum(List<Map<String, dynamic>> rows) =>
        rows.fold(0.0, (t, r) => t + (r['amount'] as num).toDouble());
    final balance = sum(incomes) - sum(spendings);
    expect(incomes, isNotEmpty);
    final totalBalance = find.byKey(const ValueKey('home-total-balance'));
    await pumpUntil(tester, totalBalance);
    expect(tester.widget<Text>(totalBalance).data, formatMoney(balance));

    // The time-of-day greeting is shown.
    final now = DateTime.now();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data == greetingFor(now) ||
                w.data == greetingFor(now.add(const Duration(minutes: 1)))),
      ),
      findsOneWidget,
    );

    // The most recent seeded spending is listed.
    final latest =
        await client
            .from('spendings')
            .select('id, amount')
            .order('date', ascending: false)
            .limit(1)
            .single();
    final latestRow = find.byKey(
      ValueKey('home-spending-${latest['id']}'),
      skipOffstage: false,
    );
    await pumpUntil(tester, latestRow);
    expect(
      find.descendant(
        of: latestRow,
        matching: find.text(
          plainAmount(-(latest['amount'] as num).toDouble()),
          skipOffstage: false,
        ),
        skipOffstage: false,
      ),
      findsOneWidget,
    );

    // The shell's first fetch also loaded the three seeded goals.
    final savings =
        tester
            .element(find.byType(HomeScreen))
            .read<DashboardBloc>()
            .state
            .savings;
    expect(savings, hasLength(3));

    // Switch tabs.
    await tapTab(tester, 1);
    await pumpUntil(tester, find.byType(MainTransactionsScreen));
    await tapTab(tester, 2);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(GlassTabBar), findsOneWidget);

    // Statistics opens on this month; its year view matches a per-month
    // sum(amount) of the user's spendings.
    final label = find.byKey(const ValueKey('stats-period-label'));
    await pumpUntil(tester, label);
    expect(
      tester.widget<Text>(label).data,
      StatsPeriod.containing(StatsPeriodKind.month, now).label,
    );
    await tester.tap(find.byKey(const ValueKey('stats-period-year')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(label).data, '${now.year}');
    final rows = await client
        .from('spendings')
        .select('amount, date')
        .gte('date', toDbTimestamp(DateTime(now.year)))
        .lt('date', toDbTimestamp(DateTime(now.year + 1)));
    final perMonth = List<double>.filled(12, 0);
    for (final row in rows) {
      perMonth[parseRequiredDate(row['date']).month - 1] += parseAmount(
        row['amount'],
      );
    }
    // Home's week chart sits offstage in its own tab; read Statistics'.
    final chart = tester.widget<BarChart>(
      find.descendant(
        of: find.byType(StatisticsScreen),
        matching: find.byKey(const ValueKey('expense-chart')),
        skipOffstage: false,
      ),
    );
    final bars = [for (final g in chart.data.barGroups) g.barRods.single.toY];
    expect(bars, hasLength(12));
    for (var m = 0; m < 12; m++) {
      expect(bars[m], closeTo(perMonth[m], 0.001), reason: 'month ${m + 1}');
    }
    expect(perMonth.any((v) => v > 0), isTrue);

    // Savings lists the seeded goals with their category icons.
    await tapTab(tester, 3);
    await pumpUntil(tester, find.byKey(const ValueKey('savings-total-saved')));
    await pumpUntil(tester, find.text('Flutter course'));
    await tester.pump(const Duration(milliseconds: 500));

    // Back to Home: still populated (no blank tab).
    await tapTab(tester, 0);
    expect(find.text('Demo Fox'), findsWidgets);

    // Profile opens inside the Home tab; sign out.
    await tester.tap(find.byType(UserAvatar));
    await pumpUntil(tester, find.byType(ProfileScreen));
    // Wait for the page's slide-in to end: the button starts off screen.
    await tapWhenSteady(tester, find.byKey(const ValueKey('profile-sign-out')));
    // Sign-out asks for confirmation first.
    final confirmSignOut = find.widgetWithText(
      CupertinoDialogAction,
      'Sign out',
    );
    await pumpUntil(tester, confirmSignOut);
    await tester.tap(confirmSignOut);
    await pumpUntil(tester, find.byType(SignInScreen));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(CupertinoAlertDialog), findsNothing);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator).first).canPop(),
      isFalse,
    );
  });
}
