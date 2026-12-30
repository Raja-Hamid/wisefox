import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';

abstract class SessionEvent extends Equatable {
  const SessionEvent();

  @override
  List<Object?> get props => [];
}

/// Starts listening to the auth stream. Add it once, right after creating the
/// bloc; repeats are dropped.
class SessionStarted extends SessionEvent {
  const SessionStarted();
}

/// The new password was saved. The session status falls back to whatever
/// the auth stream last said (signed in, after a successful reset).
class RecoveryFinished extends SessionEvent {
  const RecoveryFinished();
}

/// The user left the reset screen without saving a new password. A no-op
/// unless recovering; otherwise the recovery session is signed out and the
/// status moves to `unauthenticated`.
class RecoveryAbandoned extends SessionEvent {
  const RecoveryAbandoned();
}

/// A sign-up that opened a session succeeded. Sets
/// [SessionState.justSignedUp] so the shell can show its welcome toast.
class SignUpCompleted extends SessionEvent {
  const SignUpCompleted();
}

/// The shell has shown the welcome toast; clears
/// [SessionState.justSignedUp].
class WelcomeShown extends SessionEvent {
  const WelcomeShown();
}

/// Internal: one value from the auth stream.
class SessionAuthChanged extends SessionEvent {
  final Either<Failure, AuthStatus> change;

  const SessionAuthChanged(this.change);

  @override
  List<Object?> get props => [change];
}
