import 'dart:async';

import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/authorization/data/datasources/auth_remote_data_source.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;

  AuthRepositoryImpl({required this.remoteDataSource});

  @override
  String? get currentUserId => remoteDataSource.currentUserId;

  @override
  Future<Either<Failure, SignUpResult>> signUp({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) => _run(
    () => remoteDataSource.signUp(
      firstName: firstName,
      lastName: lastName,
      email: email,
      password: password,
    ),
  );

  @override
  Future<Either<Failure, AuthEntity>> signIn({
    required String email,
    required String password,
  }) => _run(() async {
    final model = await remoteDataSource.signIn(
      email: email,
      password: password,
    );
    return model.toEntity();
  });

  @override
  Future<Either<Failure, Unit>> requestPasswordReset({required String email}) =>
      _runUnit(() => remoteDataSource.requestPasswordReset(email: email));

  @override
  Future<Either<Failure, Unit>> verifyRecoveryOtp({
    required String email,
    required String token,
  }) => _runUnit(
    () => remoteDataSource.verifyRecoveryOtp(email: email, token: token),
  );

  @override
  Future<Either<Failure, Unit>> updatePassword({required String newPassword}) =>
      _runUnit(() => remoteDataSource.updatePassword(newPassword: newPassword));

  @override
  Future<Either<Failure, Unit>> reauthenticate({
    required String email,
    required String currentPassword,
  }) => _runUnit(
    () => remoteDataSource.reauthenticate(
      email: email,
      currentPassword: currentPassword,
    ),
  );

  @override
  Stream<Either<Failure, AuthStatus>> watchAuthStatus() =>
      remoteDataSource.authStateChanges().transform(
        StreamTransformer.fromHandlers(
          handleData: (status, sink) => sink.add(Right(status)),
          // Errors become Left values so listeners never see a stream error.
          handleError:
              (error, _, sink) =>
                  sink.add(Left(Failure(friendlyErrorMessage(error)))),
        ),
      );

  Future<Either<Failure, T>> _run<T>(Future<T> Function() body) async {
    try {
      return Right(await body());
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    } catch (e) {
      return Left(Failure(friendlyErrorMessage(e)));
    }
  }

  Future<Either<Failure, Unit>> _runUnit(Future<void> Function() body) =>
      _run(() async {
        await body();
        return unit;
      });
}
