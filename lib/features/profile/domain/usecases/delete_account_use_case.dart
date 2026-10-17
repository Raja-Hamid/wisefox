import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';

/// Deletes the signed-in user's avatar files and account, then signs out.
class DeleteAccountUseCase implements UseCase<Unit, NoParams> {
  final ProfileRepository repository;

  DeleteAccountUseCase({required this.repository});

  @override
  Future<Either<Failure, Unit>> call(NoParams params) {
    return repository.deleteAccount();
  }
}
