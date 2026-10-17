// End-to-end session flow on a device against the local Supabase stack.
//
//   flutter test integration_test/session_flow_test.dart -d <device> \
//     --dart-define-from-file=env/local.android.json
//
// Run `supabase db reset` first so the demo user has its seeded data.
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/main.dart' as app;

/// Pumps frames until [finder] matches (spinners never let pumpAndSettle
/// finish).
Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  final texts = find
      .byType(Text)
      .evaluate()
      .map((e) => (e.widget as Text).data)
      .whereType<String>()
      .join(' | ');
  final screens = tester.allWidgets
      .map((w) => w.runtimeType.toString())
      .where((n) => n.endsWith('Screen') || n.contains('Error') || n.endsWith('Shell'))
      .toSet()
      .join(', ');
  throw TestFailure(
    'Timed out waiting for $finder. On screen: $texts. Widgets: $screens',
  );
}

Future<void> tapTab(WidgetTester tester, int index) async {
  final bar = tester.getRect(find.byType(CupertinoTabBar));
  final slot = bar.width / 4;
  await tester.tapAt(Offset(bar.left + slot * (index + 0.5), bar.center.dy));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign in, see own data, switch tabs, sign out', (tester) async {
    // Overflow reports from fixed-size cards are Phase 3 layout work.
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

    // A session restored from an earlier run: sign out first.
    if (find.byType(HomeScreen).evaluate().isNotEmpty) {
      await Supabase.instance.client.auth.signOut();
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    if (find.byType(OnboardingScreens).evaluate().isNotEmpty) {
      await tester.tap(find.text('Skip'));
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    await tester.pump(const Duration(milliseconds: 600));

    // Sign in.
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'demo@wisefox.test');
    await tester.enterText(fields.at(1), 'password123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.text('Sign In').last);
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
    await pumpUntil(tester, find.text('Rs.$balance'));

    // The shell's first fetch also loaded the three seeded goals.
    final savings =
        tester
            .element(find.byType(HomeScreen))
            .read<DashboardBloc>()
            .state
            .savings;
    expect(savings, hasLength(3));

    // Switch tabs. The Savings tab is not opened here: SavingsCard loads
    // category icons that don't exist yet (Phase 3), and the failed asset
    // loads are uncaught errors in the test zone.
    await tapTab(tester, 1);
    await pumpUntil(tester, find.text('Main Transactions'));
    await tapTab(tester, 2);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CupertinoTabBar), findsOneWidget);

    // Back to Home: still populated (no blank tab).
    await tapTab(tester, 0);
    expect(find.text('Demo Fox'), findsWidgets);

    // Profile opens inside the Home tab; sign out.
    await tester.tap(find.text('Welcome Back!'));
    await pumpUntil(tester, find.byType(ProfileScreen));
    await pumpUntil(tester, find.byIcon(CupertinoIcons.square_arrow_right));
    await tester.tap(find.byIcon(CupertinoIcons.square_arrow_right));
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
