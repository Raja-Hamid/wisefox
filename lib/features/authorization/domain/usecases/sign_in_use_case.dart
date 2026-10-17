import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';

class SignInParams {
  final AuthEntity entity;
  final String password;

  SignInParams({required this.entity, required this.password});
}

class SignInUseCase implements UseCase<AuthEntity, SignInParams> {
  final AuthRepository repository;

  SignInUseCase({required this.repository});

  @override
  Future<Either<Failure, AuthEntity>> call(SignInParams params) {
    return repository.signIn(
      email: params.entity.email ?? '',
      password: params.password,
    );
  }
}
