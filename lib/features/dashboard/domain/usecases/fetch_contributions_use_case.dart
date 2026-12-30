import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';

/// Params: the savings goal id. Returns its contributions, newest first.
class FetchContributionsUseCase
    implements UseCase<List<SavingContributionEntity>, String> {
  final DashboardRepository repository;

  FetchContributionsUseCase({required this.repository});

  @override
  Future<Either<Failure, List<SavingContributionEntity>>> call(String params) {
    return repository.getContributions(savingId: params);
  }
}
