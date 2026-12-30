import 'package:equatable/equatable.dart';

/// What the app gate shows.
enum SessionStatus {
  /// The restored session has not been reported yet (splash).
  unknown,

  /// Signed in: show the app.
  authenticated,

  /// No session: show Onboarding or Sign In.
  unauthenticated,

  /// A recovery code was verified (so a session exists) but the new password
  /// is not saved yet: stay on the reset screen.
  recovering,
}

class SessionState extends Equatable {
  final SessionStatus status;

  /// The signed-in (or recovering) user's id; null without a session.
  final String? userId;

  /// True from a sign-up that opened a session until the shell reports
  /// [WelcomeShown]. Cleared on sign-out.
  final bool justSignedUp;

  const SessionState({
    this.status = SessionStatus.unknown,
    this.userId,
    this.justSignedUp = false,
  });

  bool get isAuthenticated => status == SessionStatus.authenticated;

  /// `listenWhen` helper for the gate: only a status change navigates, so
  /// token refreshes and `userUpdated` events never rebuild the shell.
  static bool statusChanged(SessionState previous, SessionState current) =>
      previous.status != current.status;

  SessionState copyWith({
    SessionStatus? status,
    String? userId,
    bool clearUserId = false,
    bool? justSignedUp,
  }) {
    return SessionState(
      status: status ?? this.status,
      userId: clearUserId ? null : (userId ?? this.userId),
      justSignedUp: justSignedUp ?? this.justSignedUp,
    );
  }

  @override
  List<Object?> get props => [status, userId, justSignedUp];
}
