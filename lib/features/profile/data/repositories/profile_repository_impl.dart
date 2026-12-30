import 'dart:typed_data';

import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  final ProfileRemoteDataSource remoteDataSource;

  ProfileRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, ProfileEntity>> fetchProfileData() =>
      _run(() async => (await remoteDataSource.fetchProfileData()).toEntity());

  @override
  Future<Either<Failure, ProfileEntity>> updateProfile({
    required String firstName,
    required String lastName,
  }) => _run(
    () async =>
        (await remoteDataSource.updateProfile(
          firstName: firstName,
          lastName: lastName,
        )).toEntity(),
  );

  @override
  Future<Either<Failure, ProfileEntity>> updateCurrency({
    required String code,
  }) => _run(
    () async => (await remoteDataSource.updateCurrency(code: code)).toEntity(),
  );

  @override
  Future<Either<Failure, ProfileEntity>> uploadAvatar({
    required Uint8List bytes,
    required String contentType,
  }) => _run(
    () async =>
        (await remoteDataSource.uploadAvatar(
          bytes: bytes,
          contentType: contentType,
        )).toEntity(),
  );

  @override
  Future<Either<Failure, ProfileEntity>> removeAvatar() =>
      _run(() async => (await remoteDataSource.removeAvatar()).toEntity());

  @override
  String avatarPublicUrl(String path, {int? version}) =>
      remoteDataSource.avatarPublicUrl(path, version: version);

  @override
  Future<Either<Failure, Unit>> updatePassword({required String password}) =>
      _run(() async {
        await remoteDataSource.updatePassword(password: password);
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> deleteAccount() => _run(() async {
    await remoteDataSource.deleteAccount();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> signOut() => _run(() async {
    await remoteDataSource.signOut();
    return unit;
  });

  Future<Either<Failure, T>> _run<T>(Future<T> Function() body) async {
    try {
      return Right(await body());
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    } catch (_) {
      return const Left(Failure(ErrorMessages.generic));
    }
  }
}
