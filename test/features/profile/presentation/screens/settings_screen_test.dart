import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wisefox/app.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/change_password_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/settings_screen.dart';
import 'package:wisefox/features/profile/presentation/widgets/profile_feedback_listener.dart';

import '../../../../helpers/pump_app.dart';

class MockProfileBloc extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

void main() {
  const profile = ProfileEntity(
    id: 'u1',
    email: 'a@b.com',
    firstName: 'Ada',
    lastName: 'Lovelace',
  );
  const ready = ProfileState(status: ProfileStatus.ready, profile: profile);
  const pendingAction = ProfileAction(
    id: 1,
    kind: ProfileActionKind.pending,
    operation: ProfileOperation.changeCurrency,
    message: '',
  );

  late MockProfileBloc bloc;

  setUpAll(() => registerFallbackValue(const ProfileRefreshed()));

  setUp(() {
    bloc = MockProfileBloc();
    PackageInfo.setMockInitialValues(
      appName: 'WiseFox',
      packageName: 'com.zephyro.wisefox',
      version: '1.2.3',
      buildNumber: '42',
      buildSignature: '',
    );
  });

  void usePhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1179, 2619);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  List<BlocProvider> providers() => [
    BlocProvider<ProfileBloc>.value(value: bloc),
  ];

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('settings-list')),
        matching: find.byType(Scrollable),
      ),
    );
    // scrollUntilVisible stops as soon as an edge shows; bring it all in.
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Finder selectedIn(String code) => find.descendant(
    of: find.byKey(ValueKey('settings-currency-$code')),
    matching: find.byKey(const ValueKey('settings-currency-selected')),
  );

  group('SettingsScreen currency', () {
    testWidgets('lists every currency with its name and code', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      expect(currencyNames.keys, [
        'PKR',
        'USD',
        'EUR',
        'GBP',
        'AED',
        'SAR',
        'INR',
      ]);
      for (final entry in currencyNames.entries) {
        final tile = find.byKey(ValueKey('settings-currency-${entry.key}'));
        await scrollTo(tester, tile);
        expect(
          find.descendant(of: tile, matching: find.text(entry.value)),
          findsOneWidget,
        );
        // AED and SAR use the code as their symbol too.
        expect(
          find.descendant(of: tile, matching: find.text(entry.key)),
          findsWidgets,
        );
        expect(currencySymbols[entry.key], isNotNull);
      }
    });

    testWidgets('checks PKR when the profile has no currency', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      expect(selectedIn('PKR'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('settings-currency-selected')),
        findsOneWidget,
      );
    });

    testWidgets('checks the current currency and follows a change', (
      tester,
    ) async {
      usePhoneSize(tester);
      final controller = StreamController<ProfileState>.broadcast();
      addTearDown(controller.close);
      final usd = ready.copyWith(profile: profile.copyWith(currency: 'USD'));
      whenListen(bloc, controller.stream, initialState: usd);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      expect(selectedIn('USD'), findsOneWidget);
      expect(selectedIn('PKR'), findsNothing);

      controller.add(
        ready.copyWith(profile: profile.copyWith(currency: 'EUR')),
      );
      await tester.pump();
      expect(selectedIn('EUR'), findsOneWidget);
      expect(selectedIn('USD'), findsNothing);
    });

    testWidgets('picking another currency dispatches CurrencyChanged', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      await tester.tap(find.byKey(const ValueKey('settings-currency-GBP')));
      await tester.pump();
      verify(() => bloc.add(const CurrencyChanged('GBP'))).called(1);
    });

    testWidgets('picking the current currency sends nothing', (tester) async {
      usePhoneSize(tester);
      when(
        () => bloc.state,
      ).thenReturn(ready.copyWith(profile: profile.copyWith(currency: 'USD')));
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      await tester.tap(find.byKey(const ValueKey('settings-currency-USD')));
      await tester.pump();
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('does not dispatch while another change runs', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready.copyWith(action: pendingAction));
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      await tester.tap(find.byKey(const ValueKey('settings-currency-EUR')));
      await tester.pump();
      verifyNever(() => bloc.add(any()));
    });
  });

  group('SettingsScreen', () {
    testWidgets('About shows the app name, version and build', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());
      await tester.pumpAndSettle();

      final version = find.byKey(const ValueKey('settings-version'));
      await scrollTo(tester, version);
      expect(
        find.descendant(of: version, matching: find.text('1.2.3 (42)')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('settings-app-name')),
          matching: find.text('WiseFox'),
        ),
        findsOneWidget,
      );
    });

    test('versionLabel leaves out an empty build number', () {
      PackageInfo info(String build) => PackageInfo(
        appName: 'WiseFox',
        packageName: 'p',
        version: '2.0.0',
        buildNumber: build,
      );
      expect(SettingsScreen.versionLabel(info('7')), '2.0.0 (7)');
      expect(SettingsScreen.versionLabel(info('')), '2.0.0');
    });

    testWidgets('Change Password opens the change password screen', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      final tile = find.byKey(const ValueKey('settings-change-password'));
      await scrollTo(tester, tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(ChangePasswordScreen), findsOneWidget);
    });

    testWidgets('Sign Out asks first; Cancel does nothing', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      final tile = find.byKey(const ValueKey('settings-sign-out'));
      await scrollTo(tester, tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Are you sure you want to sign out?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('Sign Out sends SignOutRequested once confirmed', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      final tile = find.byKey(const ValueKey('settings-sign-out'));
      await scrollTo(tester, tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(CupertinoDialogAction),
          matching: find.text('Sign Out'),
        ),
      );
      await tester.pumpAndSettle();
      verify(() => bloc.add(const SignOutRequested())).called(1);
    });

    testWidgets('Delete Account opens the confirmation screen', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const SettingsScreen(), blocs: providers());

      final tile = find.byKey(const ValueKey('settings-delete-account'));
      await scrollTo(tester, tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(DeleteAccountScreen), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('section headers and footers are readable on eggWhite', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      // The app's theme, whose text style has no colour: that is what made
      // the headers near-white.
      await tester.pumpApp(
        const CupertinoTheme(data: WiseFoxApp.theme, child: SettingsScreen()),
        blocs: providers(),
      );
      await tester.pumpAndSettle();

      double luminance(Color c) => c.computeLuminance();
      double contrast(Color a, Color b) {
        final hi = luminance(a) > luminance(b) ? a : b;
        final lo = identical(hi, a) ? b : a;
        return (luminance(hi) + 0.05) / (luminance(lo) + 0.05);
      }

      final background = AppColors.eggWhite;
      for (final text in [
        'CURRENCY',
        'ACCOUNT',
        'Amounts are shown in this currency. They are not converted.',
      ]) {
        final style = DefaultTextStyle.of(
          tester.element(find.text(text)),
        ).style.merge(tester.widget<Text>(find.text(text)).style);
        expect(style.color, isNotNull, reason: '"$text" has no colour');
        expect(
          contrast(style.color!, background),
          greaterThanOrEqualTo(4.5),
          reason: '"$text" in ${style.color}',
        );
        expect(style.fontSize, lessThanOrEqualTo(14), reason: text);
      }

      final danger = find.text(
        'Permanently deletes your account and all of its data. This cannot '
        'be undone.',
      );
      await scrollTo(tester, danger);
      final dangerStyle = tester.widget<Text>(danger).style!;
      expect(contrast(dangerStyle.color!, background), greaterThan(4.5));
    });

    testWidgets('renders without a profile (after the session ended)', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(const ProfileState());
      await tester.pumpApp(const SettingsScreen(), blocs: providers());
      expect(selectedIn('PKR'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('DeleteAccountScreen', () {
    const field = ValueKey('delete-confirm-field');
    const button = ValueKey('delete-account-confirm');

    bool enabled(WidgetTester tester) =>
        tester.widget<CupertinoButton>(find.byKey(button)).onPressed != null;

    testWidgets('explains everything that is deleted', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());

      expect(DeleteAccountScreen.deletedItems, hasLength(6));
      for (final item in DeleteAccountScreen.deletedItems) {
        expect(find.text(item), findsOneWidget);
      }
      for (final word in [
        'profile',
        'incomes',
        'spendings',
        'goals',
        'contribution',
        'photo',
      ]) {
        expect(
          DeleteAccountScreen.deletedItems.any((i) => i.contains(word)),
          isTrue,
          reason: word,
        );
      }
    });

    testWidgets('the button stays disabled until DELETE is typed exactly', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());

      expect(enabled(tester), isFalse);
      await tester.tap(find.byKey(button));
      await tester.pump();

      for (final text in [
        'delete',
        'Delete',
        'DELET',
        'DELETE ',
        ' DELETE',
        'DELETEE',
        'DELETE ACCOUNT',
      ]) {
        await tester.enterText(find.byKey(field), text);
        await tester.pump();
        expect(enabled(tester), isFalse, reason: '"$text"');
        await tester.tap(find.byKey(button));
        await tester.pump();
      }
      verifyNever(() => bloc.add(any()));

      await tester.enterText(find.byKey(field), 'DELETE');
      await tester.pump();
      expect(enabled(tester), isTrue);

      // Editing it away disables it again.
      await tester.enterText(find.byKey(field), 'DELETe');
      await tester.pump();
      expect(enabled(tester), isFalse);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('the right word in the wrong case explains why', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());
      final hint = find.byKey(const ValueKey('delete-confirm-case-hint'));

      expect(hint, findsNothing);
      for (final text in ['delete', 'Delete', 'DELETe']) {
        await tester.enterText(find.byKey(field), text);
        await tester.pump();
        expect(hint, findsOneWidget, reason: text);
        expect(find.text(DeleteAccountScreen.wrongCaseHint), findsOneWidget);
        expect(enabled(tester), isFalse);
      }
      for (final text in ['DELETE', 'DELET', 'DELETE ', 'xyz', '']) {
        await tester.enterText(find.byKey(field), text);
        await tester.pump();
        expect(hint, findsNothing, reason: '"$text"');
      }
    });

    testWidgets('the field asks for capitals with suggestions left on', (
      tester,
    ) async {
      // enableSuggestions: false makes Android use a visible-password
      // keyboard, which ignores TextCapitalization.characters.
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());
      final textField = tester.widget<CupertinoTextField>(find.byKey(field));
      expect(textField.textCapitalization, TextCapitalization.characters);
      expect(textField.enableSuggestions, isTrue);
      expect(textField.autocorrect, isFalse);
    });

    testWidgets('the button scrolls above the keyboard once it opens', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());

      await tester.tap(find.byKey(field));
      await tester.pump();
      // A keyboard covering the lower ~40% of the screen.
      tester.view.viewInsets = FakeViewPadding(bottom: 2619 * 0.4);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      final buttonBottom = tester.getBottomLeft(find.byKey(button)).dy;
      final keyboardTop = tester.view.physicalSize.height * 0.6 / 3;
      expect(buttonBottom, lessThanOrEqualTo(keyboardTop + 0.5));
    });

    testWidgets('the white card clips its scrolling content', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());
      final card = tester.widget<Container>(
        find
            .ancestor(
              of: find.byType(SingleChildScrollView),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(card.clipBehavior, Clip.antiAlias);
    });

    test('the intro text has no hard line break', () {
      // Checked in the source so the wording can wrap on its own.
      expect(
        DeleteAccountScreen.introText,
        'This permanently deletes your WiseFox account. It cannot be undone.',
      );
      expect(DeleteAccountScreen.introText, isNot(contains('\n')));
    });

    testWidgets('fires AccountDeletionRequested only after DELETE is typed', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());

      await tester.tap(find.byKey(button));
      await tester.pump();
      verifyNever(() => bloc.add(any()));

      await tester.enterText(find.byKey(field), 'DELETE');
      await tester.pump();
      await tester.tap(find.byKey(button));
      await tester.pump();
      verify(() => bloc.add(const AccountDeletionRequested())).called(1);
    });

    testWidgets('submitting the field with the wrong word does nothing', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());

      await tester.enterText(find.byKey(field), 'delete');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('does not dispatch while another change runs', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready.copyWith(action: pendingAction));
      await tester.pumpApp(const DeleteAccountScreen(), blocs: providers());

      await tester.enterText(find.byKey(field), 'DELETE');
      await tester.pump();
      await tester.tap(find.byKey(button));
      await tester.pump();
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('a failure shows the error and keeps the user here', (
      tester,
    ) async {
      usePhoneSize(tester);
      final controller = StreamController<ProfileState>.broadcast();
      addTearDown(controller.close);
      whenListen(bloc, controller.stream, initialState: ready);
      await tester.pumpApp(
        ProfileFeedbackListener(
          child: Builder(
            builder:
                (context) => CupertinoButton(
                  child: const Text('open'),
                  onPressed:
                      () => Navigator.of(context).push(
                        CupertinoPageRoute(
                          builder: (_) => const DeleteAccountScreen(),
                        ),
                      ),
                ),
          ),
        ),
        blocs: providers(),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(field), 'DELETE');
      await tester.pump();
      await tester.tap(find.byKey(button));
      await tester.pump();
      verify(() => bloc.add(const AccountDeletionRequested())).called(1);

      controller.add(
        ready.copyWith(
          action: const ProfileAction(
            id: 2,
            kind: ProfileActionKind.pending,
            operation: ProfileOperation.deleteAccount,
            message: '',
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Deleting Account'), findsOneWidget);

      controller.add(
        ready.copyWith(
          action: const ProfileAction(
            id: 3,
            kind: ProfileActionKind.failure,
            operation: ProfileOperation.deleteAccount,
            message: "Can't reach the server.",
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Deleting Account'), findsNothing);
      expect(find.text("Can't reach the server."), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.byType(DeleteAccountScreen), findsOneWidget);
      expect(
        tester.widget<CupertinoTextField>(find.byKey(field)).controller!.text,
        'DELETE',
      );
    });
  });

  group('ProfileFeedbackListener', () {
    Future<StreamController<ProfileState>> pumpListener(
      WidgetTester tester,
    ) async {
      final controller = StreamController<ProfileState>.broadcast();
      addTearDown(controller.close);
      whenListen(bloc, controller.stream, initialState: ready);
      await tester.pumpApp(
        const ProfileFeedbackListener(child: SettingsScreen()),
        blocs: providers(),
      );
      return controller;
    }

    ProfileState withAction(
      int id,
      ProfileActionKind kind,
      ProfileOperation operation, [
      String message = '',
    ]) => ready.copyWith(
      action: ProfileAction(
        id: id,
        kind: kind,
        operation: operation,
        message: message,
      ),
    );

    testWidgets('a currency change ends in a toast, not a dialog', (
      tester,
    ) async {
      usePhoneSize(tester);
      final controller = await pumpListener(tester);

      controller.add(
        withAction(
          1,
          ProfileActionKind.pending,
          ProfileOperation.changeCurrency,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Updating Currency'), findsOneWidget);

      controller.add(
        withAction(
          2,
          ProfileActionKind.success,
          ProfileOperation.changeCurrency,
          'Currency set to USD.',
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Updating Currency'), findsNothing);
      expect(find.text('Currency set to USD.'), findsOneWidget);
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Currency set to USD.'), findsNothing);
    });

    testWidgets('a failed currency change still shows the error dialog', (
      tester,
    ) async {
      usePhoneSize(tester);
      final controller = await pumpListener(tester);
      controller.add(
        withAction(
          1,
          ProfileActionKind.failure,
          ProfileOperation.changeCurrency,
          'Some values are invalid',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      expect(find.text('Some values are invalid'), findsOneWidget);
    });

    testWidgets('a deleted account closes the loader and confirms with a '
        'toast that outlives the screen', (tester) async {
      usePhoneSize(tester);
      final controller = await pumpListener(tester);
      controller.add(
        withAction(
          1,
          ProfileActionKind.pending,
          ProfileOperation.deleteAccount,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Deleting Account'), findsOneWidget);

      controller.add(
        withAction(
          2,
          ProfileActionKind.success,
          ProfileOperation.deleteAccount,
          'Your account has been deleted.',
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Deleting Account'), findsNothing);
      expect(find.byType(CupertinoAlertDialog), findsNothing);

      expect(find.text('Your account has been deleted.'), findsOneWidget);

      // The gate replaces every route with Sign In; the toast sits in the
      // root overlay and stays.
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushAndRemoveUntil(
            CupertinoPageRoute<void>(
              builder: (_) => const CupertinoPageScaffold(child: Text('in')),
            ),
            (_) => false,
          );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('in'), findsOneWidget);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('Your account has been deleted.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Your account has been deleted.'), findsNothing);
    });

    testWidgets('sign-out shows no toast', (tester) async {
      usePhoneSize(tester);
      final controller = await pumpListener(tester);
      controller.add(
        withAction(
          1,
          ProfileActionKind.success,
          ProfileOperation.signOut,
          'Signed out.',
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Signed out.'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
