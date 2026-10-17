import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';

class VerifyRecoveryOtpParams {
  final String email;
  final String token;

  VerifyRecoveryOtpParams({required this.email, required this.token});
}

/// Exchanges the emailed recovery code for a session; follow it with
/// [SetNewPasswordUseCase].
class VerifyRecoveryOtpUseCase
    implements UseCase<Unit, VerifyRecoveryOtpParams> {
  final AuthRepository repository;

  VerifyRecoveryOtpUseCase({required this.repository});

  @override
  Future<Either<Failure, Unit>> call(VerifyRecoveryOtpParams params) {
    return repository.verifyRecoveryOtp(
      email: params.email,
      token: params.token,
    );
  }
}
