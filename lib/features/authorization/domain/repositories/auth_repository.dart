import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';

abstract interface class AuthRepository {
  /// The signed-in user's id, or null without a session.
  String? get currentUserId;

  Future<Either<Failure, SignUpResult>> signUp({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  });

  Future<Either<Failure, AuthEntity>> signIn({
    required String email,
    required String password,
  });

  Future<Either<Failure, Unit>> requestPasswordReset({required String email});

  Future<Either<Failure, Unit>> verifyRecoveryOtp({
    required String email,
    required String token,
  });

  Future<Either<Failure, Unit>> updatePassword({required String newPassword});

  Future<Either<Failure, Unit>> reauthenticate({
    required String email,
    required String currentPassword,
  });

  /// Session changes, starting with the restored session. Stream errors are
  /// delivered as `Left(Failure)` values; the stream itself never errors.
  Stream<Either<Failure, AuthStatus>> watchAuthStatus();
}
