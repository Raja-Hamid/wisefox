import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/watch_auth_status_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/sign_out_use_case.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';

class _MockWatchAuthStatus extends Mock implements WatchAuthStatusUseCase {}

class _MockSignOut extends Mock implements SignOutUseCase {}

void main() {
  late _MockWatchAuthStatus watch;
  late _MockSignOut signOut;
  late StreamController<Either<Failure, AuthStatus>> auth;
  String? userId;

  setUpAll(() => registerFallbackValue(NoParams()));

  setUp(() {
    watch = _MockWatchAuthStatus();
    signOut = _MockSignOut();
    when(() => signOut(any())).thenAnswer((_) async => const Right(unit));
    auth = StreamController<Either<Failure, AuthStatus>>();
    userId = null;
    when(() => watch()).thenAnswer((_) => auth.stream);
  });

  tearDown(() {
    auth.close();
  });

  SessionBloc build() => SessionBloc(
    watchAuthStatusUseCase: watch,
    signOutUseCase: signOut,
    currentUserId: () => userId,
  )..add(const SessionStarted());

  /// Pushes [status] (with [id] as the current user) and lets it settle.
  Future<void> push(AuthStatus status, {String? id}) async {
    userId = id;
    auth.add(Right(status));
    await Future<void>.delayed(Duration.zero);
  }

  const signedIn = SessionState(
    status: SessionStatus.authenticated,
    userId: 'u1',
  );
  const signedOut = SessionState(status: SessionStatus.unauthenticated);
  const recovering = SessionState(
    status: SessionStatus.recovering,
    userId: 'u1',
  );

  test('starts unknown', () {
    expect(build().state, const SessionState());
  });

  blocTest<SessionBloc, SessionState>(
    'maps the restored session, sign-out and sign-in',
    build: build,
    act: (_) async {
      await push(AuthStatus.authenticated, id: 'u1');
      await push(AuthStatus.unauthenticated);
      await push(AuthStatus.authenticated, id: 'u2');
    },
    expect:
        () => [
          signedIn,
          signedOut,
          const SessionState(status: SessionStatus.authenticated, userId: 'u2'),
        ],
  );

  blocTest<SessionBloc, SessionState>(
    'a missing session resolves to unauthenticated',
    build: build,
    act: (_) => push(AuthStatus.unauthenticated),
    expect: () => [signedOut],
  );

  blocTest<SessionBloc, SessionState>(
    'token refreshes and userUpdated (authenticated again) change nothing',
    build: build,
    act: (_) async {
      await push(AuthStatus.authenticated, id: 'u1');
      await push(AuthStatus.authenticated, id: 'u1'); // tokenRefreshed
      await push(AuthStatus.authenticated, id: 'u1'); // userUpdated
    },
    expect: () => [signedIn],
  );

  blocTest<SessionBloc, SessionState>(
    'a stream error resolves the splash from the current user, then is '
    'ignored',
    build: build,
    act: (_) async {
      userId = 'u1';
      auth.add(const Left(Failure('Refresh failed')));
      await Future<void>.delayed(Duration.zero);
      userId = null;
      auth.add(const Left(Failure('Refresh failed')));
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => [signedIn],
  );

  blocTest<SessionBloc, SessionState>(
    'recovery stays recovering through userUpdated until RecoveryFinished, '
    'then lands on authenticated',
    build: build,
    act: (bloc) async {
      await push(AuthStatus.unauthenticated);
      await push(AuthStatus.passwordRecovery, id: 'u1'); // code verified
      await push(AuthStatus.authenticated, id: 'u1'); // password saved
      await push(AuthStatus.authenticated, id: 'u1'); // token refreshed
      bloc.add(const RecoveryFinished());
    },
    expect: () => [signedOut, recovering, signedIn],
  );

  blocTest<SessionBloc, SessionState>(
    'a failed password save keeps the session recovering through a token '
    'refresh',
    build: build,
    act: (_) async {
      await push(AuthStatus.unauthenticated);
      await push(AuthStatus.passwordRecovery, id: 'u1');
      // The save failed, so no RecoveryFinished; the stream keeps going.
      await push(AuthStatus.authenticated, id: 'u1'); // tokenRefreshed
    },
    expect: () => [signedOut, recovering],
    verify: (bloc) => expect(bloc.state.status, SessionStatus.recovering),
  );

  blocTest<SessionBloc, SessionState>(
    'abandoning a verified reset signs out instead of opening the app',
    build: build,
    act: (bloc) async {
      await push(AuthStatus.unauthenticated);
      await push(AuthStatus.passwordRecovery, id: 'u1'); // code verified
      bloc.add(const RecoveryAbandoned()); // save failed, user left
      await Future<void>.delayed(Duration.zero);
      await push(AuthStatus.unauthenticated); // the sign-out lands
    },
    expect: () => [signedOut, recovering, signedOut],
    verify: (_) => verify(() => signOut(any())).called(1),
  );

  blocTest<SessionBloc, SessionState>(
    'RecoveryAbandoned after RecoveryFinished (screen disposed after a '
    'successful save) is a no-op',
    build: build,
    act: (bloc) async {
      await push(AuthStatus.passwordRecovery, id: 'u1');
      bloc
        ..add(const RecoveryFinished())
        ..add(const RecoveryAbandoned());
    },
    expect: () => [recovering, signedIn],
    verify: (_) => verifyNever(() => signOut(any())),
  );

  blocTest<SessionBloc, SessionState>(
    'RecoveryAbandoned outside recovery does nothing',
    build: build,
    act: (bloc) async {
      await push(AuthStatus.authenticated, id: 'u1');
      bloc.add(const RecoveryAbandoned());
    },
    expect: () => [signedIn],
    verify: (_) => verifyNever(() => signOut(any())),
  );

  blocTest<SessionBloc, SessionState>(
    'sign-out during recovery wins; a later RecoveryFinished is a no-op',
    build: build,
    act: (bloc) async {
      await push(AuthStatus.passwordRecovery, id: 'u1');
      await push(AuthStatus.unauthenticated);
      bloc.add(const RecoveryFinished());
    },
    expect: () => [recovering, signedOut],
  );

  blocTest<SessionBloc, SessionState>(
    'RecoveryFinished outside recovery does nothing',
    build: build,
    act: (bloc) async {
      await push(AuthStatus.authenticated, id: 'u1');
      bloc.add(const RecoveryFinished());
    },
    expect: () => [signedIn],
  );

  blocTest<SessionBloc, SessionState>(
    'justSignedUp is set by SignUpCompleted, kept across the sign-in event, '
    'and cleared by WelcomeShown',
    build: build,
    act: (bloc) async {
      await push(AuthStatus.unauthenticated);
      bloc.add(const SignUpCompleted());
      await Future<void>.delayed(Duration.zero);
      await push(AuthStatus.authenticated, id: 'u1');
      bloc.add(const WelcomeShown());
    },
    expect:
        () => [
          signedOut,
          const SessionState(
            status: SessionStatus.unauthenticated,
            justSignedUp: true,
          ),
          const SessionState(
            status: SessionStatus.authenticated,
            userId: 'u1',
            justSignedUp: true,
          ),
          signedIn,
        ],
  );

  blocTest<SessionBloc, SessionState>(
    'sign-out clears justSignedUp',
    build: build,
    act: (bloc) async {
      await push(AuthStatus.authenticated, id: 'u1');
      bloc.add(const SignUpCompleted());
      await Future<void>.delayed(Duration.zero);
      await push(AuthStatus.unauthenticated);
    },
    expect:
        () => [
          signedIn,
          const SessionState(
            status: SessionStatus.authenticated,
            userId: 'u1',
            justSignedUp: true,
          ),
          signedOut,
        ],
  );

  test('a second SessionStarted does not subscribe twice', () async {
    final bloc = build()..add(const SessionStarted());
    await Future<void>.delayed(Duration.zero);
    verify(() => watch()).called(1);
    await bloc.close();
  });

  test('statusChanged ignores same-status updates', () {
    expect(SessionState.statusChanged(signedIn, signedIn), isFalse);
    expect(
      SessionState.statusChanged(signedIn, signedIn.copyWith(userId: 'u2')),
      isFalse,
    );
    expect(SessionState.statusChanged(signedIn, signedOut), isTrue);
  });
}
