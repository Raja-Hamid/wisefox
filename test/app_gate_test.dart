import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/app.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/onboarding/data/onboarding_store.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/features/onboarding/presentation/screens/splash_screen.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState>
    implements AuthBloc {}

class _MockSessionBloc extends MockBloc<SessionEvent, SessionState>
    implements SessionBloc {}

/// Counts pushes on the root navigator.
class _PushCounter extends NavigatorObserver {
  int pushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes++;
  }
}

const _shellText = 'SHELL';

/// testWidgets that ignores RenderFlex overflow reports: the test font is
/// wider than Plus Jakarta Sans, and the splash/onboarding/auth layouts use
/// fixed sizes (their layout is Phase 3 work).
void gateTest(String description, Future<void> Function(WidgetTester) body) {
  testWidgets(description, (tester) async {
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      original?.call(details);
    };
    try {
      await body(tester);
    } finally {
      FlutterError.onError = original;
    }
  });
}

void main() {
  late _MockSessionBloc session;
  late _MockAuthBloc auth;
  late StreamController<SessionState> sessionStates;
  late StreamController<AuthState> authStates;
  late InMemoryOnboardingStore store;

  setUpAll(() => registerFallbackValue(const SessionStarted()));

  setUp(() {
    session = _MockSessionBloc();
    auth = _MockAuthBloc();
    sessionStates = StreamController<SessionState>.broadcast();
    authStates = StreamController<AuthState>.broadcast();
    store = InMemoryOnboardingStore();
    whenListen(auth, authStates.stream, initialState: const AuthState());
  });

  tearDown(() async {
    await sessionStates.close();
    await authStates.close();
  });

  Future<void> pumpGate(
    WidgetTester tester, {
    SessionState initial = const SessionState(),
    List<NavigatorObserver> observers = const [],
  }) async {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    whenListen(session, sessionStates.stream, initialState: initial);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(393, 873),
        minTextAdapt: true,
        splitScreenMode: true,
        child: MultiBlocProvider(
          providers: [
            BlocProvider<SessionBloc>.value(value: session),
            BlocProvider<AuthBloc>.value(value: auth),
          ],
          child: WiseFoxApp(
            onboardingStore: store,
            navigatorObservers: observers,
            shellBuilder:
                (_) => const CupertinoPageScaffold(
                  child: Center(child: Text(_shellText)),
                ),
          ),
        ),
      ),
    );
  }

  Future<void> setStatus(WidgetTester tester, SessionState state) async {
    sessionStates.add(state);
    await tester.pumpAndSettle();
  }

  NavigatorState rootNavigator(WidgetTester tester) =>
      tester.state<NavigatorState>(find.byType(Navigator).first);

  const authenticated = SessionState(
    status: SessionStatus.authenticated,
    userId: 'u1',
  );
  const unauthenticated = SessionState(status: SessionStatus.unauthenticated);

  gateTest('the splash waits while the session is unknown', (tester) async {
    await pumpGate(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(SplashScreen), findsOneWidget);
  });

  gateTest('first launch without a session shows Onboarding', (tester) async {
    await pumpGate(tester);
    await setStatus(tester, unauthenticated);
    expect(find.byType(OnboardingScreens), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(rootNavigator(tester).canPop(), isFalse);
  });

  gateTest('a later launch without a session shows Sign In', (tester) async {
    store.seen = true;
    await pumpGate(tester);
    await setStatus(tester, unauthenticated);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(OnboardingScreens), findsNothing);
    expect(rootNavigator(tester).canPop(), isFalse);
  });

  gateTest('a session resolved before the first frame still routes', (
    tester,
  ) async {
    await pumpGate(tester, initial: authenticated);
    await tester.pumpAndSettle();
    expect(find.text(_shellText), findsOneWidget);
  });

  gateTest('Skip marks onboarding seen and replaces it with Sign In', (
    tester,
  ) async {
    await pumpGate(tester);
    await setStatus(tester, unauthenticated);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(store.seen, isTrue);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(rootNavigator(tester).canPop(), isFalse);
  });

  gateTest('authenticated opens the shell as the only route', (tester) async {
    await pumpGate(tester);
    await setStatus(tester, authenticated);
    expect(find.text(_shellText), findsOneWidget);
    expect(rootNavigator(tester).canPop(), isFalse);
  });

  gateTest('a token refresh or userUpdated causes no navigation', (
    tester,
  ) async {
    final counter = _PushCounter();
    await pumpGate(tester, observers: [counter]);
    await setStatus(tester, authenticated);
    final pushesWithShell = counter.pushes;
    final shellElement = tester.element(find.text(_shellText));
    // Same status, new user id (refresh/userUpdated) and a justSignedUp flip.
    await setStatus(
      tester,
      const SessionState(status: SessionStatus.authenticated, userId: 'u1b'),
    );
    await setStatus(
      tester,
      const SessionState(
        status: SessionStatus.authenticated,
        userId: 'u1b',
        justSignedUp: true,
      ),
    );
    expect(find.text(_shellText), findsOneWidget);
    // The very same shell element: nothing was pushed or rebuilt as new.
    expect(
      identical(tester.element(find.text(_shellText)), shellElement),
      isTrue,
    );
    expect(counter.pushes, pushesWithShell);
  });

  gateTest('sign-out shows Sign In as the only route, never Onboarding', (
    tester,
  ) async {
    // Even if the flag was somehow lost, leaving a session goes to Sign In.
    await pumpGate(tester);
    await setStatus(tester, authenticated);
    await setStatus(tester, unauthenticated);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(OnboardingScreens), findsNothing);
    expect(find.text(_shellText), findsNothing);
    expect(rootNavigator(tester).canPop(), isFalse);
  });

  gateTest('recovering stays put; finishing the reset opens the shell', (
    tester,
  ) async {
    store.seen = true;
    await pumpGate(tester);
    await setStatus(tester, unauthenticated);
    await setStatus(
      tester,
      const SessionState(status: SessionStatus.recovering, userId: 'u1'),
    );
    expect(find.byType(SignInScreen), findsOneWidget);
    await setStatus(tester, authenticated);
    expect(find.text(_shellText), findsOneWidget);
  });

  gateTest('abandoning a reset stays on the signed-out stack', (tester) async {
    store.seen = true;
    final counter = _PushCounter();
    await pumpGate(tester, observers: [counter]);
    await setStatus(tester, unauthenticated);
    await setStatus(
      tester,
      const SessionState(status: SessionStatus.recovering, userId: 'u1'),
    );
    final pushes = counter.pushes;
    await setStatus(tester, unauthenticated);
    expect(counter.pushes, pushes);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.text(_shellText), findsNothing);
  });

  group('welcome flag', () {
    AuthState signUp(int id, {required bool needsConfirmation}) => AuthState(
      action: AuthAction(
        id: id,
        kind: AuthActionKind.success,
        operation: AuthOperation.signUp,
        message: 'Account created',
      ),
      signUpResult: SignUpResult(
        userId: 'u1',
        needsEmailConfirmation: needsConfirmation,
      ),
    );

    gateTest('a session-opening sign-up flags the welcome, even after '
        'the gate left Sign Up', (tester) async {
      await pumpGate(tester);
      // The session usually opens before the sign-up result arrives.
      await setStatus(tester, authenticated);
      authStates.add(signUp(1, needsConfirmation: false));
      await tester.pump();
      verify(() => session.add(const SignUpCompleted())).called(1);
    });

    gateTest('a sign-up that needs confirmation flags nothing', (tester) async {
      await pumpGate(tester);
      await setStatus(tester, unauthenticated);
      authStates.add(signUp(1, needsConfirmation: true));
      await tester.pump();
      verifyNever(() => session.add(const SignUpCompleted()));
    });
  });
}
