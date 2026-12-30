import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/change_password_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/settings_screen.dart';
import 'package:wisefox/features/profile/presentation/widgets/profile_feedback_listener.dart';
import 'package:wisefox/features/profile/presentation/widgets/profile_tile.dart';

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

  late MockProfileBloc bloc;

  setUpAll(() => registerFallbackValue(const ProfileRefreshed()));

  setUp(() {
    bloc = MockProfileBloc();
    when(() => bloc.isClosed).thenReturn(false);
  });

  // The screens are laid out for a phone (393x873 design size).
  void usePhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1179, 2619);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  List<BlocProvider> providers() => [
    BlocProvider<ProfileBloc>.value(value: bloc),
  ];

  testWidgets('ProfileScreen shows a spinner, not a blank, before data', (
    tester,
  ) async {
    usePhoneSize(tester);
    when(() => bloc.state).thenReturn(const ProfileState());
    await tester.pumpApp(const ProfileScreen(), blocs: providers());
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    verifyNever(() => bloc.add(any()));
  });

  testWidgets('ProfileScreen renders the profile while a mutation runs', (
    tester,
  ) async {
    usePhoneSize(tester);
    when(() => bloc.state).thenReturn(
      ready.copyWith(
        action: const ProfileAction(
          id: 1,
          kind: ProfileActionKind.pending,
          operation: ProfileOperation.changeCurrency,
          message: '',
        ),
      ),
    );
    await tester.pumpApp(const ProfileScreen(), blocs: providers());
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('ProfileScreen shows an inline retry on load failure', (
    tester,
  ) async {
    usePhoneSize(tester);
    when(() => bloc.state).thenReturn(
      const ProfileState(status: ProfileStatus.failure, loadError: 'Offline'),
    );
    await tester.pumpApp(const ProfileScreen(), blocs: providers());
    expect(find.text('Offline'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    verify(() => bloc.add(const ProfileRefreshed())).called(1);
  });

  testWidgets('EditProfile prefills, submits twice, and closes on success', (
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
                        builder: (_) => const EditProfileScreen(),
                      ),
                    ),
              ),
        ),
      ),
      blocs: providers(),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final fields = find.byType(CupertinoTextField);
    expect(find.text('Ada'), findsWidgets);
    expect(find.text('Lovelace'), findsWidgets);

    await tester.enterText(fields.at(0), 'Grace');
    await tester.tap(find.text('Save profile'));
    await tester.enterText(fields.at(1), 'Hopper');
    await tester.tap(find.text('Save profile'));
    verify(
      () => bloc.add(
        const ProfileUpdated(firstName: 'Grace', lastName: 'Lovelace'),
      ),
    ).called(1);
    verify(
      () => bloc.add(
        const ProfileUpdated(firstName: 'Grace', lastName: 'Hopper'),
      ),
    ).called(1);

    controller.add(
      ready.copyWith(
        action: const ProfileAction(
          id: 7,
          kind: ProfileActionKind.success,
          operation: ProfileOperation.updateProfile,
          message: 'Profile updated successfully.',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EditProfileScreen), findsNothing);
    expect(find.text('Profile updated successfully.'), findsOneWidget);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('EditProfile stays open on another screen\'s success', (
    tester,
  ) async {
    usePhoneSize(tester);
    final controller = StreamController<ProfileState>.broadcast();
    addTearDown(controller.close);
    whenListen(bloc, controller.stream, initialState: ready);
    await tester.pumpApp(const EditProfileScreen(), blocs: providers());

    controller.add(
      ready.copyWith(
        action: const ProfileAction(
          id: 3,
          kind: ProfileActionKind.success,
          operation: ProfileOperation.changeCurrency,
          message: 'Currency updated.',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EditProfileScreen), findsOneWidget);
  });

  group('ProfileScreen', () {
    testWidgets('shows "?" and the email when the first name is empty', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(
        const ProfileState(
          status: ProfileStatus.ready,
          profile: ProfileEntity(id: 'u1', email: 'x@y.com', firstName: ''),
        ),
      );
      await tester.pumpApp(const ProfileScreen(), blocs: providers());
      expect(tester.takeException(), isNull);
      expect(find.text('?'), findsOneWidget);
      expect(find.text('x@y.com'), findsOneWidget);
    });

    testWidgets('does not crash with no names at all', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(
        const ProfileState(
          status: ProfileStatus.ready,
          profile: ProfileEntity(id: 'u1'),
        ),
      );
      await tester.pumpApp(const ProfileScreen(), blocs: providers());
      expect(tester.takeException(), isNull);
      expect(find.text('?'), findsOneWidget);
      expect(find.text('Your profile'), findsOneWidget);
    });

    testWidgets('shows the email under the name', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ProfileScreen(), blocs: providers());
      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('a@b.com'), findsOneWidget);
    });

    testWidgets('Back and Sign out are labeled for screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ProfileScreen(), blocs: providers());
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      expect(find.bySemanticsLabel('Sign out'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('sign-out asks first; Cancel does nothing', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ProfileScreen(), blocs: providers());

      await tester.tap(find.byKey(const ValueKey('profile-sign-out')));
      await tester.pumpAndSettle();
      expect(find.text('Are you sure you want to sign out?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Are you sure you want to sign out?'), findsNothing);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('sign-out sends SignOutRequested once confirmed', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ProfileScreen(), blocs: providers());

      await tester.tap(find.byKey(const ValueKey('profile-sign-out')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(CupertinoDialogAction),
          matching: find.text('Sign out'),
        ),
      );
      await tester.pumpAndSettle();
      verify(() => bloc.add(const SignOutRequested())).called(1);
    });

    testWidgets('Settings opens the settings screen', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ProfileScreen(), blocs: providers());

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('Settings are coming soon.'), findsNothing);
    });

    testWidgets('the rows use the brand colours, not the '
        'system blue', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ProfileScreen(), blocs: providers());

      expect(find.byType(ProfileTile), findsNWidgets(3));
      final link = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(const ValueKey('profile-edit')),
          matching: find.text('Edit profile'),
        ),
      );
      expect(link.text.style?.color, AppColors.ink);
      // The icon in its circle and the chevron, for each row.
      final icons = find.descendant(
        of: find.byType(ProfileTile),
        matching: find.byType(Icon),
      );
      expect(icons, findsNWidgets(6));
      for (final icon in tester.widgetList<Icon>(icons)) {
        expect(
          icon.color,
          icon.icon == CupertinoIcons.chevron_forward
              ? AppColors.muted
              : AppColors.indigo,
        );
      }

      await tester.tap(find.byKey(const ValueKey('profile-edit')));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);
    });
  });

  group('large text on a small phone', () {
    for (final (name, screen) in <(String, Widget)>[
      ('Profile', const ProfileScreen()),
      ('Edit profile', const EditProfileScreen()),
      ('Change password', const ChangePasswordScreen()),
      ('Settings', const SettingsScreen()),
      ('Delete account', const DeleteAccountScreen()),
    ]) {
      testWidgets('$name fits, with readable text and large targets', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        PackageInfo.setMockInitialValues(
          appName: 'WiseFox',
          packageName: 'com.zephyro.wisefox',
          version: '1.2.3',
          buildNumber: '42',
          buildSignature: '',
        );
        tester.view.physicalSize = const Size(720, 1280);
        tester.view.devicePixelRatio = 2;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        when(() => bloc.state).thenReturn(ready);
        await tester.pumpApp(screen, blocs: providers());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  });

  group('EditProfileScreen', () {
    testWidgets('submits the prefilled names without any edits', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const EditProfileScreen(), blocs: providers());

      await tester.tap(find.text('Save profile'));
      await tester.pump();
      expect(find.text('Please enter your name'), findsNothing);
      verify(
        () => bloc.add(
          const ProfileUpdated(firstName: 'Ada', lastName: 'Lovelace'),
        ),
      ).called(1);
    });

    testWidgets('prefills once the profile arrives after opening', (
      tester,
    ) async {
      usePhoneSize(tester);
      final controller = StreamController<ProfileState>.broadcast();
      addTearDown(controller.close);
      whenListen(bloc, controller.stream, initialState: const ProfileState());
      await tester.pumpApp(const EditProfileScreen(), blocs: providers());

      controller.add(ready);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save profile'));
      await tester.pump();
      verify(
        () => bloc.add(
          const ProfileUpdated(firstName: 'Ada', lastName: 'Lovelace'),
        ),
      ).called(1);
    });

    testWidgets('blocks an emptied name and shows the error', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const EditProfileScreen(), blocs: providers());

      await tester.enterText(find.byType(CupertinoTextField).first, '');
      await tester.tap(find.text('Save profile'));
      await tester.pump();
      verifyNever(() => bloc.add(any()));
      expect(find.textContaining('name'), findsWidgets);
    });

    testWidgets('name fields use the person icon', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const EditProfileScreen(), blocs: providers());

      expect(find.byIcon(CupertinoIcons.person), findsNWidgets(2));
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('the intro is one paragraph with no hard line break', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const EditProfileScreen(), blocs: providers());

      expect(find.text(EditProfileScreen.introText), findsOneWidget);
      expect(EditProfileScreen.introText, isNot(contains('\n')));
    });

    testWidgets('does not crash with an empty first name', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(
        const ProfileState(
          status: ProfileStatus.ready,
          profile: ProfileEntity(id: 'u1', email: 'a@b.com', firstName: ''),
        ),
      );
      await tester.pumpApp(const EditProfileScreen(), blocs: providers());
      expect(tester.takeException(), isNull);
      expect(find.text('?'), findsOneWidget);
    });
  });

  group('ChangePasswordScreen', () {
    const currentKey = ValueKey('current-password-field');
    const newKey = ValueKey('new-password-field');
    const confirmKey = ValueKey('confirm-password-field');

    Finder input(Key key) => find.descendant(
      of: find.byKey(key),
      matching: find.byType(CupertinoTextField),
    );

    bool obscured(WidgetTester tester, Key key) =>
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(key),
                matching: find.byType(EditableText),
              ),
            )
            .obscureText;

    Future<void> fill(
      WidgetTester tester, {
      String current = 'oldpass123',
      String next = 'newpass123',
      String? confirm,
    }) async {
      await tester.enterText(input(currentKey), current);
      await tester.enterText(input(newKey), next);
      await tester.enterText(input(confirmKey), confirm ?? next);
    }

    testWidgets('every field is obscured by default', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ChangePasswordScreen(), blocs: providers());

      expect(obscured(tester, currentKey), isTrue);
      expect(obscured(tester, newKey), isTrue);
      expect(obscured(tester, confirmKey), isTrue);
    });

    testWidgets('each toggle reveals and hides only its own field', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ChangePasswordScreen(), blocs: providers());

      Finder toggle(Key key) => find.descendant(
        of: find.byKey(key),
        matching: find.byKey(const ValueKey('obscure-toggle')),
      );

      await tester.tap(toggle(newKey));
      await tester.pump();
      expect(obscured(tester, newKey), isFalse);
      expect(obscured(tester, currentKey), isTrue);
      expect(obscured(tester, confirmKey), isTrue);

      await tester.tap(toggle(newKey));
      await tester.pump();
      expect(obscured(tester, newKey), isTrue);

      await tester.tap(toggle(currentKey));
      await tester.pump();
      expect(obscured(tester, currentKey), isFalse);
    });

    testWidgets('requires the current password', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ChangePasswordScreen(), blocs: providers());

      await fill(tester, current: '');
      await tester.tap(find.widgetWithText(AuroraButton, 'Change password'));
      await tester.pump();
      expect(find.text('Please enter your current password'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('rejects a confirmation that does not match', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ChangePasswordScreen(), blocs: providers());

      await fill(tester, confirm: 'different123');
      await tester.tap(find.widgetWithText(AuroraButton, 'Change password'));
      await tester.pump();
      expect(find.text('Passwords do not match'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('rejects a new password equal to the current one', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ChangePasswordScreen(), blocs: providers());

      await fill(tester, current: 'samepass123', next: 'samepass123');
      await tester.tap(find.widgetWithText(AuroraButton, 'Change password'));
      await tester.pump();
      expect(
        find.text('New password must be different from the current one'),
        findsOneWidget,
      );
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('sends the current and new password', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(const ChangePasswordScreen(), blocs: providers());

      await fill(tester);
      await tester.tap(find.widgetWithText(AuroraButton, 'Change password'));
      await tester.pump();
      verify(
        () => bloc.add(
          const PasswordChangeRequested(
            currentPassword: 'oldpass123',
            newPassword: 'newpass123',
          ),
        ),
      ).called(1);
    });

    testWidgets('does not submit while another change is running', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(
        ready.copyWith(
          action: const ProfileAction(
            id: 1,
            kind: ProfileActionKind.pending,
            operation: ProfileOperation.changePassword,
            message: '',
          ),
        ),
      );
      await tester.pumpApp(const ChangePasswordScreen(), blocs: providers());
      await fill(tester);
      await tester.tap(find.widgetWithText(AuroraButton, 'Change password'));
      await tester.pump();
      verifyNever(() => bloc.add(any()));
    });

    Future<StreamController<ProfileState>> openFromButton(
      WidgetTester tester,
    ) async {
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
                          builder: (_) => const ChangePasswordScreen(),
                        ),
                      ),
                ),
          ),
        ),
        blocs: providers(),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('clears and closes on success', (tester) async {
      usePhoneSize(tester);
      final controller = await openFromButton(tester);
      await fill(tester);
      final fields =
          tester
              .widgetList<CupertinoTextField>(find.byType(CupertinoTextField))
              .toList();

      controller.add(
        ready.copyWith(
          action: const ProfileAction(
            id: 9,
            kind: ProfileActionKind.success,
            operation: ProfileOperation.changePassword,
            message: 'Password updated successfully.',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ChangePasswordScreen), findsNothing);
      expect(find.text('Password updated successfully.'), findsOneWidget);
      for (final field in fields) {
        expect(field.controller!.text, isEmpty);
      }
    });

    testWidgets('stays open with its input on failure', (tester) async {
      usePhoneSize(tester);
      final controller = await openFromButton(tester);
      await fill(tester);

      controller.add(
        ready.copyWith(
          action: const ProfileAction(
            id: 10,
            kind: ProfileActionKind.failure,
            operation: ProfileOperation.changePassword,
            message: 'Current password is incorrect.',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Current password is incorrect.'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(ChangePasswordScreen), findsOneWidget);
      expect(
        tester.widget<CupertinoTextField>(input(newKey)).controller!.text,
        'newpass123',
      );
    });
  });
}
