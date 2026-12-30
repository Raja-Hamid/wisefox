import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';

/// Returns the row as saved by the database.
class UpdateIncomeUseCase implements UseCase<IncomeEntity, IncomeEntity> {
  final DashboardRepository repository;

  UpdateIncomeUseCase({required this.repository});

  @override
  Future<Either<Failure, IncomeEntity>> call(IncomeEntity params) {
    return repository.updateIncome(entity: params);
  }
}
