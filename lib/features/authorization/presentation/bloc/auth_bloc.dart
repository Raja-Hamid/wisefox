import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';
import 'package:wisefox/features/authorization/domain/usecases/request_password_reset_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/set_new_password_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_in_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_up_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/verify_recovery_otp_use_case.dart';

import 'auth_event.dart';
import 'auth_state.dart';

export 'auth_event.dart';
export 'auth_state.dart';

/// Runs the auth forms (sign in, sign up, password reset). It reports each
/// result as a one-shot [AuthAction] and never navigates: the session gate
/// reacts to `SessionBloc` instead.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final SignUpUseCase signUpUseCase;
  final SignInUseCase signInUseCase;
  final RequestPasswordResetUseCase requestPasswordResetUseCase;
  final VerifyRecoveryOtpUseCase verifyRecoveryOtpUseCase;
  final SetNewPasswordUseCase setNewPasswordUseCase;

  int _nextActionId = 0;

  /// The email whose recovery code was verified but whose new password has
  /// not been saved yet. A code works only once, so a retry after a failed
  /// save skips straight to saving the password.
  String? _verifiedRecoveryEmail;

  AuthBloc({
    required this.signUpUseCase,
    required this.signInUseCase,
    required this.requestPasswordResetUseCase,
    required this.verifyRecoveryOtpUseCase,
    required this.setNewPasswordUseCase,
  }) : super(const AuthState()) {
    on<AuthEvent>(_onEvent, transformer: sequential());
  }

  Future<void> _onEvent(AuthEvent event, Emitter<AuthState> emit) {
    return switch (event) {
      SignInRequested() => _signIn(event, emit),
      SignUpRequested() => _signUp(event, emit),
      PasswordResetRequested() => _requestReset(event, emit),
      RecoveryCodeSubmitted() => _resetPassword(event, emit),
      _ => Future.value(),
    };
  }

  Future<void> _signIn(SignInRequested event, Emitter<AuthState> emit) async {
    emit(state.copyWith(pending: AuthOperation.signIn));
    final result = await signInUseCase(
      SignInParams(entity: event.entity, password: event.password),
    );
    _report(emit, AuthOperation.signIn, result, (_) => 'Signed in');
  }

  Future<void> _signUp(SignUpRequested event, Emitter<AuthState> emit) async {
    emit(state.copyWith(pending: AuthOperation.signUp));
    final result = await signUpUseCase(
      SignUpParams(entity: event.entity, password: event.password),
    );
    _report(
      emit,
      AuthOperation.signUp,
      result,
      (signUp) =>
          signUp.needsEmailConfirmation
              ? 'Check your inbox to confirm your email, then sign in.'
              : 'Account created',
      signUpResult: result.toNullable(),
    );
  }

  Future<void> _requestReset(
    PasswordResetRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(pending: AuthOperation.requestPasswordReset));
    _verifiedRecoveryEmail = null;
    final email = event.email.trim();
    final result = await requestPasswordResetUseCase(
      RequestPasswordResetParams(email: email),
    );
    _report(
      emit,
      AuthOperation.requestPasswordReset,
      result,
      (_) => 'We sent a 6-digit code to $email',
    );
  }

  Future<void> _resetPassword(
    RecoveryCodeSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(pending: AuthOperation.resetPassword));
    final email = event.email.trim();

    if (_verifiedRecoveryEmail != email) {
      final verified = await verifyRecoveryOtpUseCase(
        VerifyRecoveryOtpParams(email: email, token: event.code.trim()),
      );
      if (verified.isLeft()) {
        _report(emit, AuthOperation.resetPassword, verified, (_) => '');
        return;
      }
      _verifiedRecoveryEmail = email;
    }

    final saved = await setNewPasswordUseCase(
      SetNewPasswordParams(newPassword: event.newPassword),
    );
    if (saved.isRight()) _verifiedRecoveryEmail = null;
    _report(
      emit,
      AuthOperation.resetPassword,
      saved,
      (_) => 'Your password was updated',
    );
  }

  void _report<T>(
    Emitter<AuthState> emit,
    AuthOperation operation,
    Either<Failure, T> result,
    String Function(T value) successMessage, {
    SignUpResult? signUpResult,
  }) {
    final action = result.fold(
      (failure) => AuthAction(
        id: ++_nextActionId,
        kind: AuthActionKind.failure,
        operation: operation,
        message: failure.displayMessage,
      ),
      (value) => AuthAction(
        id: ++_nextActionId,
        kind: AuthActionKind.success,
        operation: operation,
        message: successMessage(value),
      ),
    );
    emit(
      state.copyWith(
        clearPending: true,
        action: action,
        signUpResult: signUpResult,
      ),
    );
  }
}
