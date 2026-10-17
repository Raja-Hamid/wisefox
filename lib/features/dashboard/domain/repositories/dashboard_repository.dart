import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/dashboard/domain/entities/dashboard_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

/// Add and update return the entity as saved by the database (with its id).
/// Delete returns the id of the deleted row.
abstract interface class DashboardRepository {
  Future<Either<Failure, DashboardEntity>> getDashboardData();

  //SAVINGS
  Future<Either<Failure, List<SavingEntity>>> getSavings();
  Future<Either<Failure, SavingEntity>> addSaving({
    required SavingEntity entity,
  });
  Future<Either<Failure, SavingEntity>> updateSaving({
    required SavingEntity entity,
  });
  Future<Either<Failure, String>> deleteSaving({required String id});

  //SAVING CONTRIBUTIONS
  Future<Either<Failure, List<SavingContributionEntity>>> getContributions({
    required String savingId,
  });

  /// Returns the goal with its updated `savedAmount`.
  Future<Either<Failure, SavingEntity>> addContribution({
    required String savingId,
    required double amount,
    required DateTime date,
    String? note,
  });

  //SPENDINGS
  Future<Either<Failure, List<SpendingEntity>>> getSpendings();
  Future<Either<Failure, SpendingEntity>> addSpending({
    required SpendingEntity entity,
  });
  Future<Either<Failure, SpendingEntity>> updateSpending({
    required SpendingEntity entity,
  });
  Future<Either<Failure, String>> deleteSpending({required String id});

  //INCOMES
  Future<Either<Failure, List<IncomeEntity>>> getIncomes();
  Future<Either<Failure, IncomeEntity>> addIncome({
    required IncomeEntity entity,
  });
  Future<Either<Failure, IncomeEntity>> updateIncome({
    required IncomeEntity entity,
  });
  Future<Either<Failure, String>> deleteIncome({required String id});
}
