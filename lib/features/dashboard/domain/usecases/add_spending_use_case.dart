import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';

/// Returns the row as saved by the database.
class AddSpendingUseCase implements UseCase<SpendingEntity, SpendingEntity> {
  final DashboardRepository repository;

  AddSpendingUseCase({required this.repository});

  @override
  Future<Either<Failure, SpendingEntity>> call(SpendingEntity params) {
    return repository.addSpending(entity: params);
  }
}
