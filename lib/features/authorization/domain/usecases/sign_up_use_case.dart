import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';

class SignUpParams {
  final AuthEntity entity;
  final String password;

  SignUpParams({required this.entity, required this.password});
}

class SignUpUseCase implements UseCase<SignUpResult, SignUpParams> {
  final AuthRepository repository;

  SignUpUseCase({required this.repository});

  @override
  Future<Either<Failure, SignUpResult>> call(SignUpParams params) {
    return repository.signUp(
      firstName: params.entity.firstName ?? '',
      lastName: params.entity.lastName ?? '',
      email: params.entity.email ?? '',
      password: params.password,
    );
  }
}
