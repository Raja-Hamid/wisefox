import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:wisefox/features/dashboard/data/models/income_model.dart';
import 'package:wisefox/features/dashboard/data/models/saving_model.dart';
import 'package:wisefox/features/dashboard/data/models/spending_model.dart';
import 'package:wisefox/features/dashboard/domain/entities/dashboard_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  final DashboardRemoteDataSource remoteDataSource;

  DashboardRepositoryImpl({required this.remoteDataSource});

  /// Runs [body] and turns any error into a [Failure].
  Future<Either<Failure, T>> _run<T>(Future<T> Function() body) async {
    try {
      return Right(await body());
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    } catch (e) {
      return Left(Failure(friendlyErrorMessage(e)));
    }
  }

  @override
  Future<Either<Failure, DashboardEntity>> getDashboardData() =>
      _run(() => remoteDataSource.getDashboardData());

  // INCOMES

  @override
  Future<Either<Failure, List<IncomeEntity>>> getIncomes() =>
      _run(() => remoteDataSource.getIncomes());

  @override
  Future<Either<Failure, IncomeEntity>> addIncome({
    required IncomeEntity entity,
  }) => _run(
    () => remoteDataSource.addIncome(
      income: IncomeModel.fromEntity(entity: entity),
    ),
  );

  @override
  Future<Either<Failure, IncomeEntity>> updateIncome({
    required IncomeEntity entity,
  }) => _run(
    () => remoteDataSource.updateIncome(
      income: IncomeModel.fromEntity(entity: entity),
    ),
  );

  @override
  Future<Either<Failure, String>> deleteIncome({required String id}) =>
      _run(() => remoteDataSource.deleteIncome(id: id));

  // SPENDINGS

  @override
  Future<Either<Failure, List<SpendingEntity>>> getSpendings() =>
      _run(() => remoteDataSource.getSpendings());

  @override
  Future<Either<Failure, SpendingEntity>> addSpending({
    required SpendingEntity entity,
  }) => _run(
    () => remoteDataSource.addSpending(
      spending: SpendingModel.fromEntity(entity: entity),
    ),
  );

  @override
  Future<Either<Failure, SpendingEntity>> updateSpending({
    required SpendingEntity entity,
  }) => _run(
    () => remoteDataSource.updateSpending(
      spending: SpendingModel.fromEntity(entity: entity),
    ),
  );

  @override
  Future<Either<Failure, String>> deleteSpending({required String id}) =>
      _run(() => remoteDataSource.deleteSpending(id: id));

  // SAVINGS

  @override
  Future<Either<Failure, List<SavingEntity>>> getSavings() =>
      _run(() => remoteDataSource.getSavings());

  @override
  Future<Either<Failure, SavingEntity>> addSaving({
    required SavingEntity entity,
  }) => _run(
    () => remoteDataSource.addSaving(
      saving: SavingModel.fromEntity(entity: entity),
    ),
  );

  @override
  Future<Either<Failure, SavingEntity>> updateSaving({
    required SavingEntity entity,
  }) => _run(
    () => remoteDataSource.updateSaving(
      saving: SavingModel.fromEntity(entity: entity),
    ),
  );

  @override
  Future<Either<Failure, String>> deleteSaving({required String id}) =>
      _run(() => remoteDataSource.deleteSaving(id: id));

  // SAVING CONTRIBUTIONS

  @override
  Future<Either<Failure, List<SavingContributionEntity>>> getContributions({
    required String savingId,
  }) => _run(() => remoteDataSource.getContributions(savingId: savingId));

  @override
  Future<Either<Failure, SavingEntity>> addContribution({
    required String savingId,
    required double amount,
    required DateTime date,
    String? note,
  }) => _run(
    () => remoteDataSource.addContribution(
      savingId: savingId,
      amount: amount,
      date: date,
      note: note,
    ),
  );
}
