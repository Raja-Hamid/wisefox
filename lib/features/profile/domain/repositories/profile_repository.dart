import 'dart:typed_data';

import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';

abstract interface class ProfileRepository {
  Future<Either<Failure, ProfileEntity>> fetchProfileData();

  Future<Either<Failure, ProfileEntity>> updateProfile({
    required String firstName,
    required String lastName,
  });

  Future<Either<Failure, ProfileEntity>> updateCurrency({required String code});

  Future<Either<Failure, ProfileEntity>> uploadAvatar({
    required Uint8List bytes,
    required String contentType,
  });

  Future<Either<Failure, ProfileEntity>> removeAvatar();

  /// Public URL for [path] in the avatars bucket, versioned for cache busting.
  String avatarPublicUrl(String path, {int? version});

  Future<Either<Failure, Unit>> updatePassword({required String password});

  Future<Either<Failure, Unit>> deleteAccount();

  Future<Either<Failure, Unit>> signOut();
}
