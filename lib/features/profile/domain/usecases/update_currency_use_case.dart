import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';

class UpdateCurrencyUseCase
    implements UseCase<ProfileEntity, UpdateCurrencyParams> {
  final ProfileRepository repository;

  UpdateCurrencyUseCase({required this.repository});

  @override
  Future<Either<Failure, ProfileEntity>> call(UpdateCurrencyParams params) {
    return repository.updateCurrency(code: params.code);
  }
}

class UpdateCurrencyParams {
  /// ISO 4217 code, e.g. `USD`.
  final String code;

  const UpdateCurrencyParams({required this.code});
}
