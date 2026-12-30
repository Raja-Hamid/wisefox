import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/authorization/data/models/auth_model.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';

abstract interface class AuthRemoteDataSource {
  /// The signed-in user's id, or null without a session.
  String? get currentUserId;

  Future<AuthModel> signIn({required String email, required String password});

  Future<SignUpResult> signUp({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  });

  /// Sends the recovery email carrying a 6-digit code.
  Future<void> requestPasswordReset({required String email});

  /// Exchanges the recovery code for a session, so [updatePassword] can run.
  Future<void> verifyRecoveryOtp({
    required String email,
    required String token,
  });

  /// Sets a new password for the signed-in (or recovering) user.
  Future<void> updatePassword({required String newPassword});

  /// Confirms [currentPassword] before a sensitive change such as changing the
  /// password. Throws [ServerException] when it is wrong.
  Future<void> reauthenticate({
    required String email,
    required String currentPassword,
  });

  /// Emits the auth status on every session change, starting with the
  /// restored session. Errors arrive as [ServerException].
  Stream<AuthStatus> authStateChanges();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final SupabaseClient supabaseClient;

  AuthRemoteDataSourceImpl({required this.supabaseClient});

  GoTrueClient get _auth => supabaseClient.auth;

  @override
  String? get currentUserId => _auth.currentUser?.id;

  @override
  Future<AuthModel> signIn({required String email, required String password}) =>
      guardRemote(() async {
        // Passwords are sent exactly as typed; never trim them.
        final response = await _auth.signInWithPassword(
          email: email,
          password: password,
        );
        final user = response.user;
        if (user == null) {
          throw const ServerException(message: ErrorMessages.generic);
        }
        return AuthModel.fromUser(user);
      });

  @override
  Future<SignUpResult> signUp({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) => guardRemote(() async {
    final response = await _auth.signUp(
      email: email,
      password: password,
      data: {'first_name': firstName, 'last_name': lastName},
    );

    final user = response.user;
    if (user == null) {
      throw const ServerException(message: ErrorMessages.generic);
    }
    // With email confirmation on, Supabase answers a duplicate sign-up with a
    // fake user that has no identities instead of an error.
    final identities = user.identities;
    if (identities != null && identities.isEmpty) {
      throw const ServerException(message: ErrorMessages.userAlreadyExists);
    }
    // The profiles row is created by the on_auth_user_created trigger.
    return SignUpResult(
      userId: user.id,
      needsEmailConfirmation: response.session == null,
    );
  });

  @override
  Future<void> requestPasswordReset({required String email}) =>
      guardRemote(() => _auth.resetPasswordForEmail(email));

  @override
  Future<void> verifyRecoveryOtp({
    required String email,
    required String token,
  }) => guardRemote(() async {
    final response = await _auth.verifyOTP(
      email: email,
      token: token,
      type: OtpType.recovery,
    );
    if (response.session == null) {
      throw const ServerException(message: ErrorMessages.otpExpired);
    }
  });

  @override
  Future<void> updatePassword({required String newPassword}) =>
      guardRemote(() async {
        await _auth.updateUser(UserAttributes(password: newPassword));
      });

  @override
  Future<void> reauthenticate({
    required String email,
    required String currentPassword,
  }) => guardRemote(() async {
    final response = await _auth.signInWithPassword(
      email: email,
      password: currentPassword,
    );
    if (response.user == null) {
      throw const ServerException(message: ErrorMessages.invalidCredentials);
    }
  });

  @override
  Stream<AuthStatus> authStateChanges() =>
      _auth.onAuthStateChange
          .map(_toStatus)
          .handleError(
            (Object e) =>
                throw ServerException(message: friendlyErrorMessage(e)),
          )
          .distinct();

  static AuthStatus _toStatus(AuthState state) {
    if (state.event == AuthChangeEvent.passwordRecovery) {
      return AuthStatus.passwordRecovery;
    }
    if (state.event == AuthChangeEvent.signedOut || state.session == null) {
      return AuthStatus.unauthenticated;
    }
    return AuthStatus.authenticated;
  }
}
