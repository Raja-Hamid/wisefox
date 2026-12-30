import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';

class SignOutUseCase implements UseCase<Unit, NoParams> {
  final ProfileRepository repository;

  SignOutUseCase({required this.repository});

  @override
  Future<Either<Failure, Unit>> call(NoParams params) {
    return repository.signOut();
  }
}
