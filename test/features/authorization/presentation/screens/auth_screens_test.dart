import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/reset_password_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_up_screen.dart';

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

  Future<void> pump(WidgetTester tester, Widget screen) => tester.pumpApp(
    screen,
    blocs: [
      BlocProvider<AuthBloc>.value(value: auth),
      BlocProvider<SessionBloc>.value(value: session),
    ],
  );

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

  group('ResetPasswordScreen', () {
    testWidgets('sends the code, then submits code and new password; success '
        'ends recovery instead of navigating', (tester) async {
      await pump(tester, const ResetPasswordScreen());

      await tester.enterText(find.byType(CupertinoTextField), 'a@b.co');
      await tester.tap(find.text('Send Code'));
      await tester.pump();
      verify(
        () => auth.add(const PasswordResetRequested(email: 'a@b.co')),
      ).called(1);

      await emit(
        tester,
        const AuthState(pending: AuthOperation.requestPasswordReset),
      );
      await emit(
        tester,
        result(
          1,
          AuthOperation.requestPasswordReset,
          AuthActionKind.success,
          'We sent a 6-digit code to a@b.co',
        ),
      );
      expect(find.text('We sent a 6-digit code to a@b.co'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final fields = find.byType(CupertinoTextField);
      expect(fields, findsNWidgets(3));
      await tester.enterText(fields.at(0), '123456');
      await tester.enterText(fields.at(1), 'newsecret1');
      await tester.enterText(fields.at(2), 'newsecret1');
      await tester.tap(find.text('Reset Password').last);
      await tester.pump();
      verify(
        () => auth.add(
          const RecoveryCodeSubmitted(
            email: 'a@b.co',
            code: '123456',
            newPassword: 'newsecret1',
          ),
        ),
      ).called(1);

      await emit(tester, const AuthState(pending: AuthOperation.resetPassword));
      await emit(
        tester,
        result(
          2,
          AuthOperation.resetPassword,
          AuthActionKind.success,
          'Your password was updated',
        ),
      );
      verify(() => session.add(const RecoveryFinished())).called(1);
      // Still on the screen: the gate, not the screen, navigates.
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
    });

    /// Pumps a base page and pushes [ResetPasswordScreen] on top of it, so
    /// a stray pop would show up as the screen disappearing.
    Future<NavigatorState> pumpOnTop(WidgetTester tester) async {
      await pump(
        tester,
        const CupertinoPageScaffold(child: Center(child: Text('Base'))),
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        CupertinoPageRoute<void>(builder: (_) => const ResetPasswordScreen()),
      );
      await tester.pumpAndSettle();
      return navigator;
    }

    testWidgets('a failed reset shows the error and keeps the code step', (
      tester,
    ) async {
      await pumpOnTop(tester);
      await tester.enterText(find.byType(CupertinoTextField), 'a@b.co');
      await tester.tap(find.text('Send Code'));
      await emit(
        tester,
        result(
          1,
          AuthOperation.requestPasswordReset,
          AuthActionKind.success,
          'Sent',
        ),
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await emit(
        tester,
        result(
          2,
          AuthOperation.resetPassword,
          AuthActionKind.failure,
          'Choose a different password',
        ),
      );
      expect(find.text('Choose a different password'), findsOneWidget);
      expect(find.textContaining('Instance of'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      expect(find.text('Base'), findsNothing);
      expect(find.byType(CupertinoTextField), findsNWidgets(3));
      verifyNever(() => session.add(const RecoveryFinished()));
      verifyNever(() => session.add(const RecoveryAbandoned()));
    });

    testWidgets('leaving the screen abandons recovery, never finishes it', (
      tester,
    ) async {
      final navigator = await pumpOnTop(tester);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('Base'), findsOneWidget);
      verify(() => session.add(const RecoveryAbandoned())).called(1);
      verifyNever(() => session.add(const RecoveryFinished()));
    });
  });

  group('SignUpScreen', () {
    testWidgets('needsEmailConfirmation shows "Check your inbox"', (
      tester,
    ) async {
      await pump(tester, const SignUpScreen());
      await emit(
        tester,
        result(
          1,
          AuthOperation.signUp,
          AuthActionKind.success,
          'Check your inbox to confirm your email, then sign in.',
          signUpResult: const SignUpResult(
            userId: 'u1',
            needsEmailConfirmation: true,
          ),
        ),
      );
      expect(find.textContaining('Check your inbox'), findsOneWidget);
      expect(find.textContaining('u1'), findsNothing);
      verifyNever(() => session.add(const SignUpCompleted()));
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
  });

  group('SignInScreen', () {
    testWidgets('success closes the loading dialog and does not navigate', (
      tester,
    ) async {
      await pump(tester, const SignInScreen());
      await emit(tester, const AuthState(pending: AuthOperation.signIn));
      expect(find.text('Signing In'), findsOneWidget);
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
  });
}
