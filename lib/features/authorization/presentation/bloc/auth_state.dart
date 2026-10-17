import 'package:equatable/equatable.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';

/// A form action the auth screens can run. Used both as the in-flight marker
/// ([AuthState.pending]) and as the origin of an [AuthAction], so each screen
/// reacts only to its own results.
enum AuthOperation { signIn, signUp, requestPasswordReset, resetPassword }

enum AuthActionKind { success, failure }

/// One-shot result of a form action. [id] is unique per emission so two equal
/// results in a row still reach listeners.
class AuthAction extends Equatable {
  final int id;
  final AuthActionKind kind;
  final AuthOperation operation;
  final String message;

  const AuthAction({
    required this.id,
    required this.kind,
    required this.operation,
    required this.message,
  });

  bool get isSuccess => kind == AuthActionKind.success;

  bool get isFailure => kind == AuthActionKind.failure;

  @override
  List<Object?> get props => [id, kind, operation, message];
}

/// State of the auth forms. It never says whether a session exists; that is
/// `SessionBloc`'s job, and only the session gate navigates.
class AuthState extends Equatable {
  /// The form action currently running, if any.
  final AuthOperation? pending;

  /// The result of the last form action.
  final AuthAction? action;

  /// The outcome of the last successful sign-up.
  final SignUpResult? signUpResult;

  const AuthState({this.pending, this.action, this.signUpResult});

  bool get isSubmitting => pending != null;

  /// `listenWhen` helper: true when a new [action] was emitted.
  static bool actionChanged(AuthState previous, AuthState current) =>
      current.action != null && previous.action?.id != current.action!.id;

  /// `listenWhen` helper: true when [operation] started running.
  static bool started(
    AuthState previous,
    AuthState current,
    AuthOperation operation,
  ) => current.pending == operation && previous.pending != operation;

  AuthState copyWith({
    AuthOperation? pending,
    bool clearPending = false,
    AuthAction? action,
    SignUpResult? signUpResult,
  }) {
    return AuthState(
      pending: clearPending ? null : (pending ?? this.pending),
      action: action ?? this.action,
      signUpResult: signUpResult ?? this.signUpResult,
    );
  }

  @override
  List<Object?> get props => [pending, action, signUpResult];
}
