import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';

class SetNewPasswordParams {
  final String newPassword;

  SetNewPasswordParams({required this.newPassword});
}

/// Sets the password of the current session (after [VerifyRecoveryOtpUseCase]
/// or [ReauthenticateUseCase]). Named apart from the profile feature's
/// `UpdatePasswordUseCase`.
class SetNewPasswordUseCase implements UseCase<Unit, SetNewPasswordParams> {
  final AuthRepository repository;

  SetNewPasswordUseCase({required this.repository});

  @override
  Future<Either<Failure, Unit>> call(SetNewPasswordParams params) {
    return repository.updatePassword(newPassword: params.newPassword);
  }
}
