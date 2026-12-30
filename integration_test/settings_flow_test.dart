// Phase 6 on a device against the local Supabase stack:
//
//   (a) as second@wisefox.test, set a profile photo through Edit Profile
//       (a fake AvatarImageSource returns a PNG drawn in the test), check it
//       shows on Edit Profile, Profile and Home and sits in storage under
//       avatars/<uid>/, then remove it;
//   (b) switch the currency to USD in Settings and check Home, Transactions,
//       Statistics and Savings all show "$", then switch back to PKR;
//   (c) sign up a throwaway user in the app, give it a row of every kind and
//       an avatar file, delete the account from Settings (typing DELETE) and
//       check the gate lands on Sign In and the credentials stop working.
//
//   supabase db reset
//   flutter test integration_test/settings_flow_test.dart -d <device> \
//     --dart-define-from-file=env/local.android.json
//
// It restores the photo and the currency of second@wisefox.test and deletes
// the throwaway user even on failure; run `supabase db reset` before and
// after anyway.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_up_screen.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:wisefox/features/dashboard/data/models/income_model.dart';
import 'package:wisefox/features/dashboard/data/models/saving_model.dart';
import 'package:wisefox/features/dashboard/data/models/spending_model.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/features/profile/data/datasources/avatar_image_source.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:wisefox/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/settings_screen.dart';
import 'package:wisefox/main.dart' as app;

import 'helpers.dart';

const _password = 'password123';

/// Hands back [avatar] instead of opening the camera or the library.
class _FakeAvatarSource implements AvatarImageSource {
  final PickedAvatar avatar;
  final picks = <AvatarSourceKind>[];

  _FakeAvatarSource(this.avatar);

  @override
  Future<PickedAvatar?> pick(AvatarSourceKind kind) async {
    picks.add(kind);
    return avatar;
  }

  @override
  Future<PickedAvatar?> retrieveLost() async => null;
}

/// A 64x64 PNG: a purple square with a dark blue disc.
Future<Uint8List> _drawPng() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 64, 64),
    ui.Paint()..color = const ui.Color(0xFFB87CD2),
  );
  canvas.drawCircle(
    const ui.Offset(32, 32),
    20,
    ui.Paint()..color = const ui.Color(0xFF42307D),
  );
  final image = await recorder.endRecording().toImage(64, 64);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<void> tapTab(WidgetTester tester, int index) async {
  final bar = tester.getRect(find.byType(CupertinoTabBar));
  final slot = bar.width / 4;
  await tester.tapAt(Offset(bar.left + slot * (index + 0.5), bar.center.dy));
  await tester.pump(const Duration(milliseconds: 500));
}

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

Future<void> back(WidgetTester tester) async {
  await tester.tap(find.byType(BackChevronButton).last);
  await tester.pump(const Duration(milliseconds: 600));
}

/// Home → Profile.
Future<void> openProfile(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(UserAvatar),
    ),
  );
  await pumpUntil(tester, find.byType(ProfileScreen));
  await tester.pump(const Duration(milliseconds: 600));
}

/// Home → Profile → Settings.
Future<void> openSettings(WidgetTester tester) async {
  await openProfile(tester);
  await tapWhenSteady(tester, find.text('Settings'));
  await pumpUntil(tester, find.byType(SettingsScreen));
  await tester.pump(const Duration(milliseconds: 600));
}

/// Whether the avatar inside [scope] shows the decoded network image (the
/// initial shows while it loads and when it fails).
bool avatarImageShown(Finder scope) {
  final avatar = find.descendant(of: scope, matching: find.byType(UserAvatar));
  final image = find.descendant(
    of: avatar,
    matching: find.byKey(const ValueKey('user-avatar-image')),
  );
  final initial = find.descendant(
    of: avatar,
    matching: find.byKey(const ValueKey('user-avatar-initial')),
  );
  return image.evaluate().isNotEmpty && initial.evaluate().isEmpty;
}

/// Pumps until [check] holds.
Future<void> pumpUntilTrue(
  WidgetTester tester,
  bool Function() check,
  String what, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (check()) return;
  }
  throw TestFailure('Timed out waiting for $what');
}

Future<void> pickCurrency(WidgetTester tester, String code) async {
  await tapWhenSteady(tester, find.byKey(ValueKey('settings-currency-$code')));
  // A toast, not a dialog: the checkmark already shows the result.
  await pumpUntil(tester, find.text('Currency set to $code.'));
  expect(find.widgetWithText(CupertinoDialogAction, 'OK'), findsNothing);
  await pumpUntil(
    tester,
    find.descendant(
      of: find.byKey(ValueKey('settings-currency-$code')),
      matching: find.byKey(const ValueKey('settings-currency-selected')),
    ),
  );
  expect(
    find.descendant(
      of: find.byKey(ValueKey('settings-currency-$code')),
      matching: find.byKey(const ValueKey('settings-currency-selected')),
    ),
    findsOneWidget,
  );
}

Future<void> signInThroughUi(
  WidgetTester tester,
  String email,
  String password,
) async {
  await tester.pump(const Duration(milliseconds: 600));
  final fields = find.byType(EditableText);
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await waitForHome(tester);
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
  var tapped = false;
  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('avatar, currency on every tab, and account deletion', (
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

    // The fake picker replaces the image_picker one registered by init().
    final png = await _drawPng();
    final fake = _FakeAvatarSource(
      PickedAvatar(bytes: png, contentType: 'image/png'),
    );
    di.unregister<AvatarImageSource>();
    di.registerSingleton<AvatarImageSource>(fake);

    // ---------------------------------------------------------------------
    // (a) Avatar, as second@wisefox.test.
    // ---------------------------------------------------------------------
    await signInThroughUi(tester, 'second@wisefox.test', _password);
    final uid = client.auth.currentUser!.id;
    final avatars = client.storage.from('avatars');
    // Restore the second user even if a step below fails.
    addTearDown(() async {
      try {
        if (client.auth.currentUser?.id != uid) {
          await client.auth.signInWithPassword(
            email: 'second@wisefox.test',
            password: _password,
          );
        }
        final ds = ProfileRemoteDataSourceImpl(supabaseClient: client);
        await ds.removeAvatar();
        await ds.updateCurrency(code: 'PKR');
        await client.auth.signOut();
      } catch (_) {}
    });
    Future<List<String>> avatarFiles() async =>
        (await avatars.list(path: uid)).map((f) => f.name).toList();
    Future<String?> avatarPath() async =>
        (await client
            .from('profiles')
            .select('avatar_path')
            .eq('id', uid)
            .single())['avatar_path'];
    expect(await avatarFiles(), isEmpty);
    expect(find.byKey(const ValueKey('user-avatar-image')), findsNothing);

    await openProfile(tester);
    await tapWhenSteady(tester, find.text('Edit Profile'));
    await pumpUntil(tester, find.byType(EditProfileScreen));
    await tester.pump(const Duration(milliseconds: 600));
    await tapWhenSteady(
      tester,
      find.byKey(const ValueKey('edit-profile-photo')),
    );
    await pumpUntil(tester, find.text(EditProfileScreen.photoSheetTitle));
    // No photo yet, so no Remove option.
    expect(find.text(EditProfileScreen.removePhotoLabel), findsNothing);
    await tester.tap(find.text(EditProfileScreen.chooseFromLibraryLabel));
    await pumpUntil(tester, find.text('Profile photo updated.'));
    expect(fake.picks, [AvatarSourceKind.gallery]);
    expect(find.byType(CupertinoAlertDialog), findsNothing);
    expect(
      find.byKey(const ValueKey('edit-profile-photo-uploading')),
      findsNothing,
    );

    // Storage and the profile row: one object, named for this upload.
    final files = await avatarFiles();
    expect(files, hasLength(1));
    expect(files.single, matches(RegExp(r'^avatar-\d+\.png$')));
    final storedPath = '$uid/${files.single}';
    expect(await avatarPath(), storedPath);
    // ignore: avoid_print
    print('settings_flow_test avatar uploaded to avatars/$storedPath');

    // Edit Profile, Profile and Home all show the decoded image.
    await pumpUntilTrue(
      tester,
      () => avatarImageShown(find.byType(EditProfileScreen)),
      'the avatar image on Edit Profile',
    );
    await back(tester);
    await pumpUntil(tester, find.byType(ProfileScreen));
    await pumpUntilTrue(
      tester,
      () => avatarImageShown(find.byType(ProfileScreen)),
      'the avatar image on Profile',
    );
    await back(tester);
    await pumpUntil(tester, find.byKey(const ValueKey('home-total-balance')));
    await pumpUntilTrue(
      tester,
      () => avatarImageShown(find.byType(HomeScreen)),
      'the avatar image on Home',
    );
    final image = tester.widget<Image>(
      find.descendant(
        of: find.descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(UserAvatar),
        ),
        matching: find.byType(Image),
      ),
    );
    final url = (image.image as NetworkImage).url;
    expect(url, endsWith('/storage/v1/object/public/avatars/$storedPath'));

    // Remove it again.
    await openProfile(tester);
    await tapWhenSteady(tester, find.text('Edit Profile'));
    await pumpUntil(tester, find.byType(EditProfileScreen));
    await tester.pump(const Duration(milliseconds: 600));
    await tapWhenSteady(
      tester,
      find.byKey(const ValueKey('edit-profile-photo')),
    );
    await pumpUntil(tester, find.text(EditProfileScreen.removePhotoLabel));
    await tester.tap(find.text(EditProfileScreen.removePhotoLabel));
    await pumpUntil(tester, find.text('Profile photo removed.'));
    expect(await avatarFiles(), isEmpty);
    expect(await avatarPath(), isNull);
    await pumpUntil(
      tester,
      find.descendant(
        of: find.byType(EditProfileScreen),
        matching: find.byKey(const ValueKey('user-avatar-initial')),
      ),
    );
    await back(tester);
    await back(tester);
    await pumpUntil(tester, find.byKey(const ValueKey('home-total-balance')));
    expect(
      find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byKey(const ValueKey('user-avatar-image')),
      ),
      findsNothing,
    );

    // ---------------------------------------------------------------------
    // (b) Currency: USD on all four tabs, then back to PKR.
    // ---------------------------------------------------------------------
    DashboardBloc bloc() =>
        tester
            .element(find.byType(HomeScreen, skipOffstage: false))
            .read<DashboardBloc>();
    expect(textOf(tester, 'home-total-balance'), startsWith('Rs.'));

    await openSettings(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('settings-currency-PKR')),
        matching: find.byKey(const ValueKey('settings-currency-selected')),
      ),
      findsOneWidget,
    );
    await pickCurrency(tester, 'USD');
    final saved =
        await client.from('profiles').select('currency').eq('id', uid).single();
    expect(saved['currency'], 'USD');
    await back(tester);
    await back(tester);
    await pumpUntil(tester, find.byKey(const ValueKey('home-total-balance')));

    // Home.
    expect(bloc().state.user?.currency, 'USD');
    expect(
      textOf(tester, 'home-total-balance'),
      formatMoney(bloc().state.totalBalance, currency: 'USD'),
    );
    expect(textOf(tester, 'home-total-balance'), startsWith(r'$'));
    expect(textOf(tester, 'home-total-saved'), r'$100,000');
    expect(find.textContaining('Rs.'), findsNothing);

    // Transactions (Income, this month): the header total and a row.
    await tapTab(tester, 1);
    await pumpUntil(tester, find.byKey(const ValueKey('transactions-total')));
    expect(textOf(tester, 'transactions-total'), r'$90,000');
    final incomeRow = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('transaction-income-'),
    );
    expect(incomeRow, findsWidgets);
    expect(
      find.descendant(
        of: incomeRow.first,
        matching: find.textContaining(r'$90,000'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Rs.'), findsNothing);

    // Statistics (this month).
    await tapTab(tester, 2);
    await pumpUntil(tester, find.byKey(const ValueKey('stats-income')));
    expect(textOf(tester, 'stats-income'), r'$90,000');
    expect(
      textOf(tester, 'stats-spending'),
      formatMoney(bloc().state.monthSpending, currency: 'USD'),
    );
    expect(textOf(tester, 'stats-spending'), startsWith(r'$'));
    expect(find.textContaining('Rs.'), findsNothing);

    // Savings.
    await tapTab(tester, 3);
    await pumpUntil(tester, find.byKey(const ValueKey('savings-total-saved')));
    expect(textOf(tester, 'savings-total-saved'), r'$100,000');
    expect(find.textContaining('Rs.'), findsNothing);

    // Back to PKR.
    await tapTab(tester, 0);
    await pumpUntil(tester, find.byKey(const ValueKey('home-total-balance')));
    await openSettings(tester);
    await pickCurrency(tester, 'PKR');
    await back(tester);
    await back(tester);
    await pumpUntil(tester, find.byKey(const ValueKey('home-total-balance')));
    expect(
      textOf(tester, 'home-total-balance'),
      formatMoney(bloc().state.totalBalance, currency: 'PKR'),
    );
    expect(textOf(tester, 'home-total-balance'), startsWith('Rs.'));
    expect(
      (await client
          .from('profiles')
          .select('currency')
          .eq('id', uid)
          .single())['currency'],
      'PKR',
    );

    // Sign out from Settings (it asks first).
    await openSettings(tester);
    await tapWhenSteady(
      tester,
      find.byKey(const ValueKey('settings-sign-out')),
    );
    await pumpUntil(
      tester,
      find.widgetWithText(CupertinoDialogAction, 'Sign Out'),
    );
    await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Sign Out'));
    await pumpUntil(tester, find.byType(SignInScreen));
    await tester.pump(const Duration(milliseconds: 600));

    // ---------------------------------------------------------------------
    // (c) Sign up a throwaway user in the app, then delete it.
    // ---------------------------------------------------------------------
    final email =
        'delete+${DateTime.now().microsecondsSinceEpoch}@wisefox.test';
    // If a step fails before the deletion, delete the user anyway.
    addTearDown(() async {
      try {
        if (client.auth.currentUser?.email != email) {
          await client.auth.signInWithPassword(
            email: email,
            password: _password,
          );
        }
        await ProfileRemoteDataSourceImpl(
          supabaseClient: client,
        ).deleteAccount();
      } catch (_) {}
    });
    tapSignUpLink(tester);
    await pumpUntil(tester, find.byType(SignUpScreen));
    await tester.pump(const Duration(milliseconds: 600));
    final fields = find.descendant(
      of: find.byType(SignUpScreen),
      matching: find.byType(EditableText),
    );
    expect(fields, findsNWidgets(5));
    await tester.enterText(fields.at(0), 'Throwaway');
    await tester.enterText(fields.at(1), 'Fox');
    await tester.enterText(fields.at(2), email);
    await tester.enterText(fields.at(3), _password);
    await tester.enterText(fields.at(4), _password);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await waitForHome(tester);
    expect(client.auth.currentUser?.email, email);
    final throwawayUid = client.auth.currentUser!.id;
    // ignore: avoid_print
    print('settings_flow_test signed up $email uid=$throwawayUid');

    // Give it a row of every kind and an avatar file, so the deletion has
    // something to remove.
    final ds = DashboardRemoteDataSourceImpl(supabaseClient: client);
    final now = DateTime.now();
    await ds.addIncome(
      income: IncomeModel(type: IncomeType.salary, amount: 1500, date: now),
    );
    await ds.addSpending(
      spending: SpendingModel(
        category: SpendingCategory.food,
        amount: 250,
        description: 'settings-flow lunch',
        date: now,
      ),
    );
    final goal = await ds.addSaving(
      saving: SavingModel(
        category: SavingsCategory.education,
        description: 'settings-flow goal',
        totalAmount: 10000,
        savedAmount: 0,
        deadline: now.add(const Duration(days: 180)),
      ),
    );
    await ds.addContribution(savingId: goal.id!, amount: 500, date: now);
    await ProfileRemoteDataSourceImpl(
      supabaseClient: client,
    ).uploadAvatar(bytes: png, contentType: 'image/png');
    Future<int> count(String table) async =>
        (await client
            .from(table)
            .select('id')
            .eq('user_id', throwawayUid)).length;
    for (final table in [
      'incomes',
      'spendings',
      'savings',
      'saving_contributions',
    ]) {
      expect(await count(table), 1, reason: table);
    }
    expect((await avatars.list(path: throwawayUid)).map((f) => f.name), [
      matches(RegExp(r'^avatar-\d+\.png$')),
    ]);
    // A moment for the psql watcher to log the counts before deletion.
    await tester.pump(const Duration(seconds: 2));

    // Settings → Delete Account.
    await openSettings(tester);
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
    final field = find.byKey(const ValueKey('delete-confirm-field'));
    final button = find.byKey(const ValueKey('delete-account-confirm'));
    bool enabled() => tester.widget<CupertinoButton>(button).onPressed != null;
    expect(enabled(), isFalse);
    await tester.enterText(field, 'delete');
    await tester.pump();
    expect(enabled(), isFalse);
    await tester.enterText(field, 'DELETE ');
    await tester.pump();
    expect(enabled(), isFalse);
    await tester.enterText(field, 'DELETE');
    await tester.pump();
    expect(enabled(), isTrue);
    await tapWhenSteady(tester, button);

    await pumpUntil(tester, find.byType(SignInScreen));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(CupertinoAlertDialog), findsNothing);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator).first).canPop(),
      isFalse,
    );
    expect(client.auth.currentSession, isNull);

    // The credentials no longer work.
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
    // ignore: avoid_print
    print('settings_flow_test deleted $email uid=$throwawayUid');
  });
}
