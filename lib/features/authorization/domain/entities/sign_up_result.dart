import 'package:equatable/equatable.dart';

/// Outcome of a successful sign-up.
class SignUpResult extends Equatable {
  final String userId;

  /// True when the backend did not open a session, i.e. the user must confirm
  /// their email before signing in. Always false on the local stack, where
  /// confirmations are off.
  final bool needsEmailConfirmation;

  const SignUpResult({
    required this.userId,
    required this.needsEmailConfirmation,
  });

  @override
  List<Object?> get props => [userId, needsEmailConfirmation];
}
