import 'auth_event.dart';
import 'auth_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/features/authorization/domain/usecases/request_password_reset_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_in_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_up_use_case.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final SignUpUseCase signUpUseCase;
  final SignInUseCase signInUseCase;
  final RequestPasswordResetUseCase requestPasswordResetUseCase;

  AuthBloc({
    required this.signUpUseCase,
    required this.signInUseCase,
    required this.requestPasswordResetUseCase,
  }) : super(AuthInitial()) {
    on<SignUpRequested>(_onSignUpRequested);
    on<SignInRequested>(_onSignInRequested);
    on<ResetPasswordRequested>(_onResetPasswordRequested);
  }

  Future<void> _onSignUpRequested(
    SignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading(screenType: AuthScreenType.signUp));
    final result = await signUpUseCase(
      SignUpParams(entity: event.entity, password: event.password),
    );
    result.fold(
      (failure) => emit(
        AuthFailure(error: failure.message, screenType: AuthScreenType.signUp),
      ),
      (result) => emit(
        Authenticated(
          user:
              result.needsEmailConfirmation
                  ? 'Account created. Check your email to confirm it.'
                  : 'Account created',
          screenType: AuthScreenType.signUp,
        ),
      ),
    );
  }

  Future<void> _onSignInRequested(
    SignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading(screenType: AuthScreenType.signIn));
    final result = await signInUseCase(
      SignInParams(entity: event.entity, password: event.password),
    );
    result.fold(
      (failure) => emit(
        AuthFailure(error: failure.message, screenType: AuthScreenType.signIn),
      ),
      (user) => emit(
        Authenticated(
          user: 'Signed in: ${user.email}',
          screenType: AuthScreenType.signIn,
        ),
      ),
    );
  }

  Future<void> _onResetPasswordRequested(
    ResetPasswordRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading(screenType: AuthScreenType.resetPassword));
    final email = event.entity.email ?? '';
    final result = await requestPasswordResetUseCase(
      RequestPasswordResetParams(email: email),
    );
    result.fold(
      (failure) => emit(
        AuthFailure(
          error: failure.message,
          screenType: AuthScreenType.resetPassword,
        ),
      ),
      (_) => emit(AuthPasswordReset(email: 'Reset code sent to $email')),
    );
  }
}
