import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';

/// Returns the row as saved by the database.
class UpdateSavingUseCase implements UseCase<SavingEntity, SavingEntity> {
  final DashboardRepository repository;

  UpdateSavingUseCase({required this.repository});

  @override
  Future<Either<Failure, SavingEntity>> call(SavingEntity params) {
    return repository.updateSaving(entity: params);
  }
}
