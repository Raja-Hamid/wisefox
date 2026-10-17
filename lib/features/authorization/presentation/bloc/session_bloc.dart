import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/watch_auth_status_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/sign_out_use_case.dart';

import 'session_event.dart';
import 'session_state.dart';

export 'session_event.dart';
export 'session_state.dart';

/// The app-wide view of the auth session, fed by the auth stream.
///
/// - Token refreshes and `userUpdated` events arrive as `authenticated` again
///   and never change [SessionState.status].
/// - Verifying a recovery code emits `passwordRecovery`, which moves the
///   session to [SessionStatus.recovering]. It stays there (whatever the
///   stream says, short of a sign-out) until [RecoveryFinished], so the gate
///   never jumps into the app mid-reset. After a successful reset the user is
///   signed in, so [RecoveryFinished] lands on `authenticated`.
/// - Leaving the reset screen before the new password is saved sends
///   [RecoveryAbandoned]: the session moves to `unauthenticated` and the
///   recovery session is signed out, so a verified code alone never opens
///   the app.
/// - Sign-out comes from the profile feature; this bloc just sees the
///   `unauthenticated` event.
class SessionBloc extends Bloc<SessionEvent, SessionState> {
  final WatchAuthStatusUseCase watchAuthStatusUseCase;

  /// Ends the recovery session on [RecoveryAbandoned].
  final SignOutUseCase signOutUseCase;

  /// Reads the current user's id. Defaults to the repository behind
  /// [watchAuthStatusUseCase].
  final String? Function() currentUserId;

  StreamSubscription<dynamic>? _subscription;

  /// Whether the auth stream last reported a live session.
  bool _hasSession = false;

  SessionBloc({
    required this.watchAuthStatusUseCase,
    required this.signOutUseCase,
    String? Function()? currentUserId,
  }) : currentUserId =
           currentUserId ??
           (() => watchAuthStatusUseCase.repository.currentUserId),
       super(const SessionState()) {
    on<SessionStarted>(_onStarted, transformer: droppable());
    on<SessionAuthChanged>(_onAuthChanged, transformer: sequential());
    on<RecoveryFinished>(_onRecoveryFinished, transformer: sequential());
    on<RecoveryAbandoned>(_onRecoveryAbandoned, transformer: sequential());
    on<SignUpCompleted>(
      (_, emit) => emit(state.copyWith(justSignedUp: true)),
      transformer: sequential(),
    );
    on<WelcomeShown>(
      (_, emit) => emit(state.copyWith(justSignedUp: false)),
      transformer: sequential(),
    );
  }

  void _onStarted(SessionStarted event, Emitter<SessionState> emit) {
    if (_subscription != null) return;
    _subscription = watchAuthStatusUseCase().listen(
      (change) => add(SessionAuthChanged(change)),
    );
  }

  void _onAuthChanged(SessionAuthChanged event, Emitter<SessionState> emit) {
    event.change.fold(
      // A stream error (e.g. a failed refresh) says nothing about the
      // session; only use it to leave the splash.
      (_) {
        if (state.status != SessionStatus.unknown) return;
        final userId = currentUserId();
        _hasSession = userId != null;
        emit(
          SessionState(
            status:
                userId == null
                    ? SessionStatus.unauthenticated
                    : SessionStatus.authenticated,
            userId: userId,
          ),
        );
      },
      (status) {
        switch (status) {
          case AuthStatus.unauthenticated:
            _hasSession = false;
            emit(const SessionState(status: SessionStatus.unauthenticated));
          case AuthStatus.passwordRecovery:
            _hasSession = true;
            emit(
              state.copyWith(
                status: SessionStatus.recovering,
                userId: currentUserId(),
                justSignedUp: false,
              ),
            );
          case AuthStatus.authenticated:
            _hasSession = true;
            final userId = currentUserId();
            if (state.status == SessionStatus.recovering) {
              // userUpdated / tokenRefreshed during the reset: stay put.
              emit(state.copyWith(userId: userId));
            } else {
              emit(
                state.copyWith(
                  status: SessionStatus.authenticated,
                  userId: userId,
                ),
              );
            }
        }
      },
    );
  }

  void _onRecoveryFinished(RecoveryFinished event, Emitter<SessionState> emit) {
    if (state.status != SessionStatus.recovering) return;
    emit(
      _hasSession
          ? state.copyWith(
            status: SessionStatus.authenticated,
            userId: currentUserId(),
          )
          : const SessionState(status: SessionStatus.unauthenticated),
    );
  }

  Future<void> _onRecoveryAbandoned(
    RecoveryAbandoned event,
    Emitter<SessionState> emit,
  ) async {
    if (state.status != SessionStatus.recovering) return;
    final hadSession = _hasSession;
    _hasSession = false;
    emit(const SessionState(status: SessionStatus.unauthenticated));
    // The verified code opened a session; drop it so the next launch (or a
    // late `authenticated` from the stream) doesn't sign the user in with
    // the old password still in place. A failure here is not actionable.
    if (hadSession) await signOutUseCase(NoParams());
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
