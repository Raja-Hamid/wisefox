import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/config/features.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/reset_password_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_up_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/verify_reset_code_screen.dart';
import 'package:wisefox/features/authorization/presentation/widgets/rounded_text_field.dart';

import '../../../../helpers/pump_app.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState>
    implements AuthBloc {}

class _MockSessionBloc extends MockBloc<SessionEvent, SessionState>
    implements SessionBloc {}

void main() {
  late _MockAuthBloc auth;
  late _MockSessionBloc session;
  late StreamController<AuthState> authStates;

  setUpAll(() {
    registerFallbackValue(const PasswordResetRequested(email: ''));
    registerFallbackValue(const RecoveryFinished());
    registerFallbackValue(const RecoveryAbandoned());
  });

  setUp(() {
    auth = _MockAuthBloc();
    session = _MockSessionBloc();
    authStates = StreamController<AuthState>.broadcast();
    whenListen(auth, authStates.stream, initialState: const AuthState());
    when(
      () => session.state,
    ).thenReturn(const SessionState(status: SessionStatus.unauthenticated));
  });

  tearDown(() => authStates.close());

  /// Pumps [screen] on a phone-sized (393x873) surface.
  Future<void> pump(WidgetTester tester, Widget screen) {
    tester.view.physicalSize = const Size(1179, 2619);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    return tester.pumpApp(
      screen,
      blocs: [
        BlocProvider<AuthBloc>.value(value: auth),
        BlocProvider<SessionBloc>.value(value: session),
      ],
    );
  }

  /// Scrolls the form until [finder] is built and visible, then taps it.
  Future<void> tapInForm(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      100,
      scrollable:
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
    );
    // It stops as soon as an edge shows; bring the middle in too.
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
  }

  /// Pumps a base page and pushes [screen] on top of it, so a stray pop
  /// would show up as the screen disappearing.
  Future<NavigatorState> pumpOnTop(WidgetTester tester, Widget screen) async {
    await pump(
      tester,
      const CupertinoPageScaffold(child: Center(child: Text('Base'))),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(CupertinoPageRoute<void>(builder: (_) => screen));
    await tester.pumpAndSettle();
    return navigator;
  }

  Future<void> emit(WidgetTester tester, AuthState state) async {
    authStates.add(state);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  AuthState result(
    int id,
    AuthOperation op,
    AuthActionKind kind,
    String message, {
    SignUpResult? signUpResult,
  }) => AuthState(
    action: AuthAction(id: id, kind: kind, operation: op, message: message),
    signUpResult: signUpResult,
  );

  CupertinoTextField textFieldOf(WidgetTester tester, String hint) =>
      tester.widget<CupertinoTextField>(
        find.byWidgetPredicate(
          (w) => w is CupertinoTextField && w.placeholder == hint,
        ),
      );

  RoundedTextField roundedOf(WidgetTester tester, String hint) =>
      tester.widget<RoundedTextField>(
        find.byWidgetPredicate(
          (w) => w is RoundedTextField && w.hintText == hint,
        ),
      );

  Finder fieldWithHint(String hint) => find.byWidgetPredicate(
    (w) => w is CupertinoTextField && w.placeholder == hint,
  );

  /// Drains toasts and other short timers so none outlive the test.
  Future<void> settleToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  group('on a small phone', () {
    const email = 'a@b.co';
    // Each screen with its last field and the button after it.
    const screens = <String, (Widget, String, String)>{
      'sign in': (SignInScreen(), 'Password', 'Sign in'),
      'sign up': (SignUpScreen(), 'Confirm password', 'Create account'),
      'reset password': (ResetPasswordScreen(), 'Email', 'Send code'),
      'verify code': (
        VerifyResetCodeScreen(email: email),
        'Confirm password',
        'Reset password',
      ),
    };

    Future<void> pumpSmall(WidgetTester tester, Widget screen) async {
      await pump(tester, screen);
      tester.view.physicalSize = const Size(720, 1280);
      tester.view.devicePixelRatio = 2;
      tester.view.padding = const FakeViewPadding(top: 48, bottom: 32);
      await tester.pumpAndSettle();
    }

    for (final MapEntry(key: name, value: (screen, last, button))
        in screens.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('$name keeps the field and its button above the keyboard '
            'at text scale $scale', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          await pumpSmall(tester, screen);
          await tester.ensureVisible(fieldWithHint(last));
          await tester.showKeyboard(fieldWithHint(last));
          const keyboard = 280.0;
          tester.view.viewInsets = const FakeViewPadding(bottom: keyboard * 2);
          await tester.pumpAndSettle();
          expect(
            tester.getRect(fieldWithHint(last)).top,
            greaterThanOrEqualTo(24),
          );
          expect(
            tester
                .getRect(
                  find.ancestor(
                    of: find.text(button),
                    matching: find.byType(AuroraButton),
                  ),
                )
                .bottom,
            lessThanOrEqualTo(640 - keyboard),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('fields scrolled out of view are still validated', (
      tester,
    ) async {
      await pumpSmall(tester, const SignUpScreen());
      await tapInForm(tester, find.text('Create account'));
      await tester.pump();
      expect(
        find.text('Name is required', skipOffstage: false),
        findsNWidgets(2),
      );
      verifyNever(() => auth.add(any()));
    });
  });

  group('ResetPasswordScreen', () {
    testWidgets('sends the code, then opens the code step for that email', (
      tester,
    ) async {
      await pumpOnTop(tester, const ResetPasswordScreen());

      await tester.enterText(find.byType(CupertinoTextField), ' a@b.co ');
      await tester.tap(find.text('Send code'));
      await tester.pump();
      verify(
        () => auth.add(const PasswordResetRequested(email: 'a@b.co')),
      ).called(1);

      await emit(
        tester,
        const AuthState(pending: AuthOperation.requestPasswordReset),
      );
      expect(find.text('Sending code'), findsOneWidget);
      await emit(
        tester,
        result(
          1,
          AuthOperation.requestPasswordReset,
          AuthActionKind.success,
          'We sent a 6-digit code to a@b.co',
        ),
      );
      await tester.pumpAndSettle();

      expect(DialogHelpers.isLoadingShown, isFalse);
      expect(find.byType(VerifyResetCodeScreen), findsOneWidget);
      expect(
        tester
            .widget<VerifyResetCodeScreen>(find.byType(VerifyResetCodeScreen))
            .email,
        'a@b.co',
      );
      expect(find.textContaining('a@b.co'), findsOneWidget);
    });

    testWidgets('an invalid email is not sent', (tester) async {
      await pump(tester, const ResetPasswordScreen());
      await tester.enterText(find.byType(CupertinoTextField), 'nope');
      await tester.tap(find.text('Send code'));
      await tester.pump();
      expect(find.text('Please enter a valid email address'), findsOneWidget);
      verifyNever(() => auth.add(any()));
    });

    testWidgets('a failed send shows the error and stays on the email step', (
      tester,
    ) async {
      await pumpOnTop(tester, const ResetPasswordScreen());
      await tester.enterText(find.byType(CupertinoTextField), 'a@b.co');
      await tester.tap(find.text('Send code'));
      await emit(
        tester,
        result(
          1,
          AuthOperation.requestPasswordReset,
          AuthActionKind.failure,
          'Too many requests',
        ),
      );
      expect(find.text('Too many requests'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(VerifyResetCodeScreen), findsNothing);
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      expect(find.text('Base'), findsNothing);
    });

    testWidgets('ignores reset results it did not ask for', (tester) async {
      await pump(tester, const ResetPasswordScreen());
      await emit(
        tester,
        result(
          1,
          AuthOperation.requestPasswordReset,
          AuthActionKind.success,
          'Sent',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VerifyResetCodeScreen), findsNothing);
      expect(find.byType(CupertinoAlertDialog), findsNothing);
    });

    testWidgets('leaving the screen abandons recovery, never finishes it', (
      tester,
    ) async {
      final navigator = await pumpOnTop(tester, const ResetPasswordScreen());
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('Base'), findsOneWidget);
      verify(() => session.add(const RecoveryAbandoned())).called(1);
      verifyNever(() => session.add(const RecoveryFinished()));
    });

    testWidgets('the Back button returns to the previous screen', (
      tester,
    ) async {
      await pumpOnTop(tester, const ResetPasswordScreen());
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Base'), findsOneWidget);
      verify(() => session.add(const RecoveryAbandoned())).called(1);
    });
  });

  group('VerifyResetCodeScreen', () {
    const email = 'a@b.co';

    Future<void> fillAndSubmit(
      WidgetTester tester, {
      String code = '123456',
      String password = 'newsecret1',
      String? confirm,
    }) async {
      await tester.enterText(fieldWithHint('Code'), code);
      await tester.enterText(fieldWithHint('New password'), password);
      await tester.enterText(
        fieldWithHint('Confirm password'),
        confirm ?? password,
      );
      await tapInForm(tester, find.text('Reset password'));
      await tester.pump();
    }

    testWidgets('the code field takes 6 digits only, with the one-time-code '
        'hint and a number keyboard', (tester) async {
      await pump(tester, const VerifyResetCodeScreen(email: email));
      await tester.enterText(fieldWithHint('Code'), '12a3-45 678');
      await tester.pump();
      final field = textFieldOf(tester, 'Code');
      expect(field.controller!.text, '123456');
      expect(field.keyboardType, TextInputType.number);
      expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
      expect(
        roundedOf(tester, 'Code').inputFormatters,
        contains(isA<FilteringTextInputFormatter>()),
      );
      await settleToasts(tester);
    });

    testWidgets('new password fields are obscured, with autofill hints and '
        'a working toggle', (tester) async {
      await pump(tester, const VerifyResetCodeScreen(email: email));
      for (final hint in ['New password', 'Confirm password']) {
        final field = textFieldOf(tester, hint);
        expect(field.obscureText, isTrue, reason: hint);
        expect(field.autofillHints, contains(AutofillHints.newPassword));
      }
      await tester.tap(find.byKey(const ValueKey('obscure-toggle')).first);
      await tester.pump();
      expect(textFieldOf(tester, 'New password').obscureText, isFalse);
      expect(textFieldOf(tester, 'Confirm password').obscureText, isTrue);
    });

    testWidgets('submits code and new password; success ends recovery '
        'instead of navigating', (tester) async {
      await pumpOnTop(tester, const VerifyResetCodeScreen(email: email));
      await fillAndSubmit(tester);
      verify(
        () => auth.add(
          const RecoveryCodeSubmitted(
            email: email,
            code: '123456',
            newPassword: 'newsecret1',
          ),
        ),
      ).called(1);

      await emit(tester, const AuthState(pending: AuthOperation.resetPassword));
      expect(find.text('Resetting password'), findsOneWidget);
      await emit(
        tester,
        result(
          1,
          AuthOperation.resetPassword,
          AuthActionKind.success,
          'Your password was updated',
        ),
      );
      await tester.pumpAndSettle();
      expect(DialogHelpers.isLoadingShown, isFalse);
      verify(() => session.add(const RecoveryFinished())).called(1);
      // Still on the screen: the gate, not the screen, navigates.
      expect(find.byType(VerifyResetCodeScreen), findsOneWidget);
    });

    testWidgets('a short code or mismatched passwords are not sent', (
      tester,
    ) async {
      await pump(tester, const VerifyResetCodeScreen(email: email));
      await fillAndSubmit(tester, code: '123', confirm: 'different1');
      expect(find.text('The code has 6 digits'), findsOneWidget);
      expect(find.text('Passwords do not match'), findsOneWidget);
      verifyNever(() => auth.add(any()));

      await tester.enterText(fieldWithHint('Code'), '');
      await tapInForm(tester, find.text('Reset password'));
      await tester.pump();
      expect(find.text('Enter the code from the email'), findsOneWidget);
      verifyNever(() => auth.add(any()));
    });

    testWidgets('a failed reset shows the error and keeps the form', (
      tester,
    ) async {
      await pumpOnTop(tester, const VerifyResetCodeScreen(email: email));
      await fillAndSubmit(tester);
      await emit(
        tester,
        result(
          1,
          AuthOperation.resetPassword,
          AuthActionKind.failure,
          'Choose a different password',
        ),
      );
      expect(find.text('Choose a different password'), findsOneWidget);
      expect(find.textContaining('Instance of'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.byType(VerifyResetCodeScreen), findsOneWidget);
      expect(find.text('Base'), findsNothing);
      expect(textFieldOf(tester, 'Code').controller!.text, '123456');
      verifyNever(() => session.add(const RecoveryFinished()));
      verifyNever(() => session.add(const RecoveryAbandoned()));
    });

    testWidgets('resend is disabled during the cooldown, then resends', (
      tester,
    ) async {
      await pump(tester, const VerifyResetCodeScreen(email: email));
      expect(find.text('Resend code in 0:30'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('resend-code')));
      await tester.pump();
      verifyNever(() => auth.add(any()));

      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Resend code in 0:20'), findsOneWidget);
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('Resend code'), findsOneWidget);

      await tester.enterText(fieldWithHint('Code'), '111111');
      await tapInForm(tester, find.text('Resend code'));
      await tester.pump();
      verify(
        () => auth.add(const PasswordResetRequested(email: email)),
      ).called(1);

      await emit(
        tester,
        const AuthState(pending: AuthOperation.requestPasswordReset),
      );
      expect(find.text('Sending code'), findsOneWidget);
      await emit(
        tester,
        result(
          1,
          AuthOperation.requestPasswordReset,
          AuthActionKind.success,
          'We sent a 6-digit code to $email',
        ),
      );
      expect(DialogHelpers.isLoadingShown, isFalse);
      expect(find.text('We sent a 6-digit code to $email'), findsOneWidget);
      // The old code is cleared and the cooldown starts again.
      expect(textFieldOf(tester, 'Code').controller!.text, isEmpty);
      expect(find.textContaining('Resend code in'), findsOneWidget);
      await settleToasts(tester);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('a failed resend shows the error and allows another try', (
      tester,
    ) async {
      await pump(
        tester,
        const VerifyResetCodeScreen(
          email: email,
          resendCooldown: Duration.zero,
        ),
      );
      await tapInForm(tester, find.text('Resend code'));
      await tester.pump();
      await emit(
        tester,
        result(
          1,
          AuthOperation.requestPasswordReset,
          AuthActionKind.failure,
          'Too many requests',
        ),
      );
      expect(find.text('Too many requests'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Resend code'), findsOneWidget);
      verifyNever(() => session.add(const RecoveryFinished()));
    });

    testWidgets('ignores code requests it did not send', (tester) async {
      await pump(tester, const VerifyResetCodeScreen(email: email));
      await emit(
        tester,
        const AuthState(pending: AuthOperation.requestPasswordReset),
      );
      expect(find.text('Sending code'), findsNothing);
      await emit(
        tester,
        result(
          1,
          AuthOperation.requestPasswordReset,
          AuthActionKind.failure,
          'Nope',
        ),
      );
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('leaving before success abandons recovery', (tester) async {
      final navigator = await pumpOnTop(
        tester,
        const VerifyResetCodeScreen(email: email),
      );
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('Base'), findsOneWidget);
      verify(() => session.add(const RecoveryAbandoned())).called(1);
      verifyNever(() => session.add(const RecoveryFinished()));
    });

    testWidgets('the Back button leaves and abandons recovery', (tester) async {
      await pumpOnTop(tester, const VerifyResetCodeScreen(email: email));
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Base'), findsOneWidget);
      verify(() => session.add(const RecoveryAbandoned())).called(1);
      verifyNever(() => session.add(const RecoveryFinished()));
    });

    testWidgets('a filled code field keeps its accessible name', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(tester, const VerifyResetCodeScreen(email: email));
      await tester.enterText(fieldWithHint('Code'), '123456');
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('^Code')), findsOneWidget);
      handle.dispose();
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('leaving after success finishes recovery first', (
      tester,
    ) async {
      final navigator = await pumpOnTop(
        tester,
        const VerifyResetCodeScreen(email: email),
      );
      await fillAndSubmit(tester);
      await emit(
        tester,
        result(1, AuthOperation.resetPassword, AuthActionKind.success, 'Ok'),
      );
      navigator.pop();
      await tester.pumpAndSettle();
      verifyInOrder([
        () => session.add(const RecoveryFinished()),
        () => session.add(const RecoveryAbandoned()),
      ]);
    });
  });

  group('SignUpScreen', () {
    testWidgets('needsEmailConfirmation shows "Check your inbox" with the '
        'email, never the user id', (tester) async {
      await pumpOnTop(tester, const SignUpScreen());
      await tester.enterText(fieldWithHint('First name'), 'Ada');
      await tester.enterText(fieldWithHint('Last name'), 'Lovelace');
      await tester.enterText(fieldWithHint('Email'), 'ada@b.co');
      await tester.enterText(fieldWithHint('Password'), 'password123');
      await tester.enterText(fieldWithHint('Confirm password'), 'password123');
      await tester.scrollUntilVisible(
        find.text('Create account'),
        100,
        scrollable:
            find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
      );
      await tester.tap(find.text('Create account'));
      await tester.pump();
      verify(() => auth.add(any(that: isA<SignUpRequested>()))).called(1);

      const userId = '3f1c2e9a-0000-4000-8000-000000000001';
      await emit(
        tester,
        result(
          1,
          AuthOperation.signUp,
          AuthActionKind.success,
          // Even a server message carrying the id must not reach the user.
          'Created $userId',
          signUpResult: const SignUpResult(
            userId: userId,
            needsEmailConfirmation: true,
          ),
        ),
      );
      expect(find.textContaining('Check your inbox'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CupertinoAlertDialog),
          matching: find.textContaining('ada@b.co'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(userId), findsNothing);
      verifyNever(() => session.add(const SignUpCompleted()));

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      // Back to the previous page (Sign In in the app).
      expect(find.text('Base'), findsOneWidget);
    });

    testWidgets('a session-opening sign-up shows nothing (the root gate '
        'flags the welcome)', (tester) async {
      await pump(tester, const SignUpScreen());
      await emit(
        tester,
        result(
          1,
          AuthOperation.signUp,
          AuthActionKind.success,
          'Account created',
          signUpResult: const SignUpResult(
            userId: 'u1',
            needsEmailConfirmation: false,
          ),
        ),
      );
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      verifyNever(() => session.add(const SignUpCompleted()));
    });

    testWidgets('name fields use the person icon, not the email icon', (
      tester,
    ) async {
      await pump(tester, const SignUpScreen());
      for (final hint in ['First name', 'Last name']) {
        final field = roundedOf(tester, hint);
        expect(field.icon, isNull, reason: hint);
        expect(field.prefixIcon, CupertinoIcons.person, reason: hint);
      }
      expect(find.byIcon(CupertinoIcons.person), findsNWidgets(2));
      expect(
        textFieldOf(tester, 'First name').autofillHints,
        contains(AutofillHints.givenName),
      );
      expect(
        textFieldOf(tester, 'Last name').autofillHints,
        contains(AutofillHints.familyName),
      );
      expect(
        textFieldOf(tester, 'Email').autofillHints,
        contains(AutofillHints.email),
      );
    });

    testWidgets('password fields are obscured with a toggle and new-password '
        'autofill', (tester) async {
      await pump(tester, const SignUpScreen());
      for (final hint in ['Password', 'Confirm password']) {
        final field = textFieldOf(tester, hint);
        expect(field.obscureText, isTrue, reason: hint);
        expect(field.autofillHints, contains(AutofillHints.newPassword));
      }
      final toggles = find.byKey(const ValueKey('obscure-toggle'));
      expect(toggles, findsNWidgets(2));
      await tester.ensureVisible(toggles.last);
      await tester.tap(toggles.last);
      await tester.pump();
      expect(textFieldOf(tester, 'Confirm password').obscureText, isFalse);
      expect(textFieldOf(tester, 'Password').obscureText, isTrue);
    });

    testWidgets('the social row is hidden behind the flag', (tester) async {
      await pump(tester, const SignUpScreen());
      expect(AppFeatures.socialLogin, isFalse);
      expect(find.textContaining('Or sign up with'), findsNothing);
      expect(find.textContaining('social account'), findsNothing);
    });
  });

  group('SignInScreen', () {
    testWidgets('success closes the loading dialog and does not navigate', (
      tester,
    ) async {
      await pump(tester, const SignInScreen());
      await emit(tester, const AuthState(pending: AuthOperation.signIn));
      expect(find.text('Signing in'), findsOneWidget);
      await emit(
        tester,
        result(1, AuthOperation.signIn, AuthActionKind.success, 'Signed in'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('ignores results of other screens', (tester) async {
      await pump(tester, const SignInScreen());
      await emit(
        tester,
        result(1, AuthOperation.signUp, AuthActionKind.failure, 'Nope'),
      );
      expect(find.byType(CupertinoAlertDialog), findsNothing);
    });

    testWidgets('email and password autofill; password obscured with a '
        'toggle; no social row', (tester) async {
      await pump(tester, const SignInScreen());
      expect(
        textFieldOf(tester, 'Email').autofillHints,
        contains(AutofillHints.email),
      );
      final password = textFieldOf(tester, 'Password');
      expect(password.obscureText, isTrue);
      expect(password.autofillHints, contains(AutofillHints.password));
      await tester.tap(find.byKey(const ValueKey('obscure-toggle')));
      await tester.pump();
      expect(textFieldOf(tester, 'Password').obscureText, isFalse);
      expect(find.textContaining('Or sign in with'), findsNothing);
    });

    testWidgets('the links open Sign up and come back', (tester) async {
      await pump(tester, const SignInScreen());
      await tester.tap(find.byKey(const ValueKey('sign-up-link')));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpScreen), findsOneWidget);
      await tapInForm(tester, find.byKey(const ValueKey('sign-in-link')));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpScreen), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('Forgot password opens the reset screen', (tester) async {
      await pump(tester, const SignInScreen());
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
    });
  });
}
