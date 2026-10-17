/// The app-level view of the Supabase auth session.
enum AuthStatus {
  /// A session exists.
  authenticated,

  /// No session (never signed in, signed out, or the session expired).
  unauthenticated,

  /// The user opened a password-recovery session and must set a new password.
  passwordRecovery,
}
