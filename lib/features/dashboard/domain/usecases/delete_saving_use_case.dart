import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';

/// Params: the id of the row to delete. Returns the deleted id, or a "Not
/// found" failure when the row is missing or belongs to someone else.
class DeleteSavingUseCase implements UseCase<String, String> {
  final DashboardRepository repository;

  DeleteSavingUseCase({required this.repository});

  @override
  Future<Either<Failure, String>> call(String params) {
    return repository.deleteSaving(id: params);
  }
}
