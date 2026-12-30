import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';

class ReauthenticateParams {
  final String email;
  final String currentPassword;

  ReauthenticateParams({required this.email, required this.currentPassword});
}

/// Confirms the current password before a sensitive change.
class ReauthenticateUseCase implements UseCase<Unit, ReauthenticateParams> {
  final AuthRepository repository;

  ReauthenticateUseCase({required this.repository});

  @override
  Future<Either<Failure, Unit>> call(ReauthenticateParams params) {
    return repository.reauthenticate(
      email: params.email,
      currentPassword: params.currentPassword,
    );
  }
}
