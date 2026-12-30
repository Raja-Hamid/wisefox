// End-to-end flow on a device against the local Supabase stack, as a user
// signed up through the app:
//
//   sign up → add an income and a spending → Home's balance → add a savings
//   goal and add money to it → rename the profile and see it on Home → sign
//   out → sign back in → the balance, both transactions and the goal's saved
//   amount are still there → delete the account from Settings.
//
//   supabase db reset
//   flutter test integration_test/app_flow_test.dart -d <device> \
//     --dart-define-from-file=env/local.android.json
//
// If a step fails before the deletion, the account is deleted anyway through
// a separate anon client.
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_up_screen.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/saving_detail_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/contribution_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:wisefox/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/settings_screen.dart';
import 'package:wisefox/main.dart' as app;

import '../test/helpers/live_supabase.dart';
import 'helpers.dart';

const _password = 'password123';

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

Future<void> tapKey(WidgetTester tester, String key) =>
    tapWhenSteady(tester, find.byKey(ValueKey(key)));

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key), skipOffstage: false)).data!;

/// Waits for the shell's success dialog and closes it.
Future<void> confirmSuccess(WidgetTester tester) async {
  final ok = find.widgetWithText(CupertinoDialogAction, 'OK');
  await pumpUntil(tester, ok);
  expect(find.text('Success'), findsOneWidget);
  await tester.tap(ok);
  await tester.pump(const Duration(milliseconds: 500));
}

/// Pumps until [finder] matches nothing (a route has finished closing).
Future<void> pumpUntilGone(WidgetTester tester, Finder finder) async {
  final end = DateTime.now().add(const Duration(seconds: 10));
  while (finder.evaluate().isNotEmpty) {
    if (DateTime.now().isAfter(end)) {
      throw TestFailure('Timed out waiting for $finder to go away');
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> back(WidgetTester tester) async {
  await tester.tap(find.byType(BackChevronButton).last);
  await tester.pump(const Duration(milliseconds: 600));
}

/// Home → Profile.
Future<void> openProfile(WidgetTester tester) async {
  await tapWhenSteady(
    tester,
    find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(UserAvatar),
    ),
  );
  await pumpUntil(tester, find.byType(ProfileScreen));
  await tester.pump(const Duration(milliseconds: 600));
}

/// Waits for Home's balance, pressing Retry once if the first load failed
/// (the local stack's PGRST303 right after sign-in).
Future<void> waitForHome(WidgetTester tester) async {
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
}

/// Fires the "Sign Up" link on Sign In (a [TextSpan] recognizer, which a tap
/// on the whole RichText can miss).
void tapSignUpLink(WidgetTester tester) {
  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    var tapped = false;
    rich.text.visitChildren((span) {
      if (span is TextSpan &&
          span.text == 'Sign Up' &&
          span.recognizer is TapGestureRecognizer) {
        (span.recognizer! as TapGestureRecognizer).onTap!();
        tapped = true;
        return false;
      }
      return true;
    });
    if (tapped) return;
  }
  throw TestFailure('No "Sign Up" link on screen');
}

Finder onHome(String text) =>
    find.descendant(of: find.byType(HomeScreen), matching: find.text(text));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign up, add data, rename, sign out and in, delete account', (
    tester,
  ) async {
    app.main();
    await pumpUntil(
      tester,
      find.byWidgetPredicate(
        (w) => w is OnboardingScreens || w is SignInScreen || w is HomeScreen,
      ),
    );
    final client = Supabase.instance.client;
    if (find.byType(HomeScreen).evaluate().isNotEmpty) {
      await client.auth.signOut();
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    if (find.byType(OnboardingScreens).evaluate().isNotEmpty) {
      await tester.tap(find.text('Skip'));
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    await tester.pump(const Duration(milliseconds: 600));

    final email = 'e2e+${DateTime.now().microsecondsSinceEpoch}@wisefox.test';
    var deleted = false;
    String? uid;
    try {
      // ---- Sign up --------------------------------------------------------
      tapSignUpLink(tester);
      await pumpUntil(tester, find.byType(SignUpScreen));
      await tester.pump(const Duration(milliseconds: 600));
      final signUpFields = find.descendant(
        of: find.byType(SignUpScreen),
        matching: find.byType(EditableText),
      );
      expect(signUpFields, findsNWidgets(5));
      await tester.enterText(signUpFields.at(0), 'Ellie');
      await tester.enterText(signUpFields.at(1), 'Fox');
      await tester.enterText(signUpFields.at(2), email);
      await tester.enterText(signUpFields.at(3), _password);
      await tester.enterText(signUpFields.at(4), _password);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await waitForHome(tester);
      expect(client.auth.currentUser?.email, email);
      uid = client.auth.currentUser!.id;
      // ignore: avoid_print
      print('app_flow_test signed up $email uid=$uid');

      DashboardBloc bloc() =>
          tester
              .element(find.byType(HomeScreen, skipOffstage: false))
              .read<DashboardBloc>();
      String money(double v) =>
          formatMoney(v, currency: bloc().state.user?.currency ?? 'PKR');
      await pumpUntil(tester, onHome('Ellie Fox'));
      expect(textOf(tester, 'home-total-balance'), money(0));

      // ---- Income 5000 and spending 1250.50 -------------------------------
      await tapTab(tester, 1);
      await pumpUntil(tester, find.byType(MainTransactionsScreen));
      await tester.tap(find.text('Income').last);
      await tester.pump(const Duration(milliseconds: 500));
      await tapKey(tester, 'transactions-add');
      await pumpUntil(tester, find.text('Add Income'));
      await tapKey(tester, 'transaction-category-salary');
      await tester.enterText(field('transaction-amount'), '5000');
      await tester.enterText(field('transaction-description'), 'e2e salary');
      await tapKey(tester, 'transaction-save');
      await confirmSuccess(tester);
      final incomeId =
          (await client
                  .from('incomes')
                  .select('id')
                  .eq('description', 'e2e salary')
                  .single())['id']
              as String;
      await pumpUntil(
        tester,
        find.byKey(ValueKey('transaction-income-$incomeId')),
      );

      await tester.tap(find.text('Spendings').last);
      await tester.pump(const Duration(milliseconds: 500));
      await tapKey(tester, 'transactions-add');
      await pumpUntil(tester, find.text('Add Spending'));
      await tapKey(tester, 'transaction-category-food');
      await tester.enterText(field('transaction-amount'), '1250.50');
      await tester.enterText(field('transaction-description'), 'e2e groceries');
      await tapKey(tester, 'transaction-save');
      await confirmSuccess(tester);
      final spendingId =
          (await client
                  .from('spendings')
                  .select('id')
                  .eq('description', 'e2e groceries')
                  .single())['id']
              as String;
      await pumpUntil(
        tester,
        find.byKey(ValueKey('transaction-spending-$spendingId')),
      );

      // ---- Home's balance -------------------------------------------------
      const balance = 5000 - 1250.50;
      await tapTab(tester, 0);
      await pumpUntil(tester, find.byType(HomeScreen));
      expect(textOf(tester, 'home-total-balance'), money(balance));
      expect(
        find.byKey(ValueKey('home-income-$incomeId'), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('home-spending-$spendingId'), skipOffstage: false),
        findsOneWidget,
      );

      // ---- A savings goal, then add money ---------------------------------
      await tapTab(tester, 3);
      await pumpUntil(tester, find.byKey(const ValueKey('savings-empty')));
      await tapWhenSteady(tester, find.text('Add a goal'));
      await pumpUntil(tester, find.byType(SavingsBottomSheet));
      await tester.pump(const Duration(milliseconds: 600));
      await tapKey(tester, 'savings-category-education');
      final goalFields = find.descendant(
        of: find.byType(SavingsBottomSheet),
        matching: find.byType(CupertinoTextField),
      );
      // Description, total, saved (left empty: nothing saved yet); the
      // deadline defaults to six months out.
      await tester.enterText(goalFields.at(0), 'e2e laptop');
      await tester.enterText(goalFields.at(1), '20000');
      await tapKey(tester, 'savings-sheet-save');
      await confirmSuccess(tester);
      final goalId =
          (await client
                  .from('savings')
                  .select('id')
                  .eq('description', 'e2e laptop')
                  .single())['id']
              as String;

      await tapKey(tester, 'savings-goal-$goalId');
      await pumpUntil(tester, find.byType(SavingDetailScreen));
      final saved = find.byKey(const ValueKey('saving-detail-saved'));
      await pumpUntil(tester, saved);
      expect(tester.widget<Text>(saved).data, money(0));
      await tapKey(tester, 'saving-add-money');
      await pumpUntil(tester, find.byType(ContributionSheet));
      await tester.enterText(field('contribution-amount'), '3000');
      await tapKey(tester, 'contribution-save');
      await confirmSuccess(tester);
      expect(tester.widget<Text>(saved).data, money(3000));
      // Re-tapping the open tab pops it back to the list.
      await tapTab(tester, 3);
      await pumpUntil(tester, find.byKey(ValueKey('savings-goal-$goalId')));
      expect(textOf(tester, 'savings-total-saved'), money(3000));

      // ---- Rename the profile and see it on Home --------------------------
      await tapTab(tester, 0);
      await pumpUntil(tester, find.byType(HomeScreen));
      await openProfile(tester);
      await tapWhenSteady(tester, find.text('Edit Profile'));
      await pumpUntil(tester, find.byType(EditProfileScreen));
      await tester.pump(const Duration(milliseconds: 600));
      final nameFields = find.descendant(
        of: find.byType(EditProfileScreen),
        matching: find.byType(EditableText),
      );
      await tester.enterText(nameFields.at(0), 'Renata');
      await tester.enterText(nameFields.at(1), 'Foxworth');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await confirmSuccess(tester);
      // Edit Profile closes itself after a successful save.
      await pumpUntilGone(tester, find.byType(EditProfileScreen));
      expect(
        find.descendant(
          of: find.byType(ProfileScreen),
          matching: find.text('Renata Foxworth'),
        ),
        findsOneWidget,
      );
      await back(tester);
      await pumpUntil(tester, onHome('Renata Foxworth'));
      expect(onHome('Ellie Fox'), findsNothing);

      // ---- Sign out from Profile (it asks first) --------------------------
      await openProfile(tester);
      await tapWhenSteady(
        tester,
        find.byKey(const ValueKey('profile-sign-out')),
      );
      final confirmSignOut = find.widgetWithText(
        CupertinoDialogAction,
        'Sign Out',
      );
      await pumpUntil(tester, confirmSignOut);
      await tester.tap(confirmSignOut);
      await pumpUntil(tester, find.byType(SignInScreen));
      await tester.pump(const Duration(milliseconds: 600));
      expect(client.auth.currentSession, isNull);

      // ---- Sign back in: everything is still there ------------------------
      final signInFields = find.byType(EditableText);
      await tester.enterText(signInFields.at(0), email);
      await tester.enterText(signInFields.at(1), _password);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await waitForHome(tester);
      expect(client.auth.currentUser?.id, uid);
      await pumpUntil(tester, onHome('Renata Foxworth'));
      expect(textOf(tester, 'home-total-balance'), money(balance));
      expect(textOf(tester, 'home-total-saved'), money(3000));

      await tapTab(tester, 1);
      await pumpUntil(tester, find.byType(MainTransactionsScreen));
      await tester.tap(find.text('Income').last);
      await tester.pump(const Duration(milliseconds: 500));
      await pumpUntil(
        tester,
        find.byKey(ValueKey('transaction-income-$incomeId')),
      );
      await tester.tap(find.text('Spendings').last);
      await tester.pump(const Duration(milliseconds: 500));
      await pumpUntil(
        tester,
        find.byKey(ValueKey('transaction-spending-$spendingId')),
      );

      await tapTab(tester, 3);
      await tapKey(tester, 'savings-goal-$goalId');
      await pumpUntil(tester, find.byType(SavingDetailScreen));
      await pumpUntil(tester, saved);
      expect(tester.widget<Text>(saved).data, money(3000));
      final goalRow =
          await client
              .from('savings')
              .select('saved_amount')
              .eq('id', goalId)
              .single();
      expect((goalRow['saved_amount'] as num).toDouble(), 3000);
      await tapTab(tester, 3);

      // ---- Settings → Delete account --------------------------------------
      await tapTab(tester, 0);
      await pumpUntil(tester, find.byType(HomeScreen));
      await openProfile(tester);
      await tapWhenSteady(tester, find.text('Settings'));
      await pumpUntil(tester, find.byType(SettingsScreen));
      await tester.pump(const Duration(milliseconds: 600));
      final deleteTile = find.byKey(const ValueKey('settings-delete-account'));
      // The list builds lazily; scroll the tile into existence first.
      await tester.scrollUntilVisible(
        deleteTile,
        200,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('settings-list')),
          matching: find.byType(Scrollable),
        ),
      );
      await tapWhenSteady(tester, deleteTile);
      await pumpUntil(tester, find.byType(DeleteAccountScreen));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(
        find.byKey(const ValueKey('delete-confirm-field')),
        'DELETE',
      );
      await tester.pump();
      await tapKey(tester, 'delete-account-confirm');
      await pumpUntil(tester, find.byType(SignInScreen));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(HomeScreen), findsNothing);
      expect(client.auth.currentSession, isNull);
      await expectLater(
        client.auth.signInWithPassword(email: email, password: _password),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'invalid_credentials',
          ),
        ),
      );
      deleted = true;
      // ignore: avoid_print
      print('app_flow_test deleted $email uid=$uid');
    } finally {
      if (!deleted) {
        // A step failed: delete the user through its own anon client, so the
        // app's session is left alone.
        // A failed cleanup is printed with the uid, so the user can be
        // removed by hand (psql in supabase_db_wisefox).
        try {
          final cleanup = await signIn(email, _password);
          try {
            await ProfileRemoteDataSourceImpl(
              supabaseClient: cleanup,
            ).deleteAccount();
          } finally {
            cleanup.dispose();
          }
        } catch (e) {
          // ignore: avoid_print
          print('app_flow_test could not delete $email uid=$uid: $e');
        }
        try {
          await client.auth.signOut();
        } catch (_) {}
        await tester.pump(const Duration(seconds: 1));
      }
    }
  });
}
