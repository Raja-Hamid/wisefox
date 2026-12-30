import 'package:equatable/equatable.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';

/// A form action on the auth screens. All of them share one sequential
/// handler, so a double tap runs them one after another, never interleaved.
abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class SignUpRequested extends AuthEvent {
  final AuthEntity entity;
  final String password;

  const SignUpRequested({required this.entity, required this.password});

  @override
  List<Object?> get props => [entity, password];
}

class SignInRequested extends AuthEvent {
  final AuthEntity entity;
  final String password;

  const SignInRequested({required this.entity, required this.password});

  @override
  List<Object?> get props => [entity, password];
}

/// Sends the recovery email with a 6-digit code to [email].
class PasswordResetRequested extends AuthEvent {
  final String email;

  const PasswordResetRequested({required this.email});

  @override
  List<Object?> get props => [email];
}

/// Verifies the emailed recovery [code] and then saves [newPassword], in one
/// handler, so success or failure is reported once.
class RecoveryCodeSubmitted extends AuthEvent {
  final String email;
  final String code;
  final String newPassword;

  const RecoveryCodeSubmitted({
    required this.email,
    required this.code,
    required this.newPassword,
  });

  @override
  List<Object?> get props => [email, code, newPassword];
}
