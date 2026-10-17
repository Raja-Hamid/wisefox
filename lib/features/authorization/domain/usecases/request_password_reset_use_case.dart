import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';

class RequestPasswordResetParams {
  final String email;

  RequestPasswordResetParams({required this.email});
}

/// Sends the recovery email with a 6-digit code.
class RequestPasswordResetUseCase
    implements UseCase<Unit, RequestPasswordResetParams> {
  final AuthRepository repository;

  RequestPasswordResetUseCase({required this.repository});

  @override
  Future<Either<Failure, Unit>> call(RequestPasswordResetParams params) {
    return repository.requestPasswordReset(email: params.email);
  }
}
