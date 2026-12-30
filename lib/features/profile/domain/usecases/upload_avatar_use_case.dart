import 'dart:typed_data';

import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';

class UploadAvatarUseCase
    implements UseCase<ProfileEntity, UploadAvatarParams> {
  final ProfileRepository repository;

  UploadAvatarUseCase({required this.repository});

  @override
  Future<Either<Failure, ProfileEntity>> call(UploadAvatarParams params) {
    return repository.uploadAvatar(
      bytes: params.bytes,
      contentType: params.contentType,
    );
  }
}

class UploadAvatarParams {
  final Uint8List bytes;

  /// `image/jpeg`, `image/png` or `image/webp`.
  final String contentType;

  const UploadAvatarParams({required this.bytes, required this.contentType});
}
