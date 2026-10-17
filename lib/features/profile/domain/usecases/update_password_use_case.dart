import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';

class UpdatePasswordUseCase implements UseCase<Unit, UpdatePasswordParams> {
  final ProfileRepository repository;

  UpdatePasswordUseCase({required this.repository});

  @override
  Future<Either<Failure, Unit>> call(UpdatePasswordParams params) {
    return repository.updatePassword(password: params.password);
  }
}

class UpdatePasswordParams {
  /// Sent as typed; never trimmed.
  final String password;

  const UpdatePasswordParams({required this.password});
}
