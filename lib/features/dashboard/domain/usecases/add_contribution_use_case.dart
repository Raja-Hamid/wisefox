import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';

/// Deposits into (positive amount) or withdraws from (negative amount) a
/// savings goal. Returns the goal with its updated `savedAmount`.
class AddContributionUseCase
    implements UseCase<SavingEntity, AddContributionParams> {
  final DashboardRepository repository;

  AddContributionUseCase({required this.repository});

  @override
  Future<Either<Failure, SavingEntity>> call(AddContributionParams params) {
    return repository.addContribution(
      savingId: params.savingId,
      amount: params.amount,
      date: params.date,
      note: params.note,
    );
  }
}

class AddContributionParams extends Equatable {
  final String savingId;

  /// Positive for a deposit, negative for a withdrawal. Must not be zero.
  final double amount;
  final DateTime date;
  final String? note;

  const AddContributionParams({
    required this.savingId,
    required this.amount,
    required this.date,
    this.note,
  });

  @override
  List<Object?> get props => [savingId, amount, date, note];
}
