import 'package:equatable/equatable.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

class DashboardEntity extends Equatable {
  final UserEntity user;
  final List<IncomeEntity> incomes;
  final List<SpendingEntity> spendings;
  final List<SavingEntity> savings;

  const DashboardEntity({
    required this.user,
    required this.incomes,
    required this.spendings,
    required this.savings,
  });

  /// Full name of the user; empty when no name is set (never "null null").
  String get userName => user.fullName;

  double get totalIncome =>
      incomes.fold<double>(0, (sum, income) => sum + income.amount);
  double get totalSpending =>
      spendings.fold<double>(0, (sum, spending) => sum + spending.amount);

  /// Income minus spending. Savings are not subtracted.
  double get totalBalance => totalIncome - totalSpending;

  /// Sum of `savedAmount` across all savings goals.
  double get totalSaved =>
      savings.fold<double>(0, (sum, saving) => sum + saving.savedAmount);

  @override
  List<Object?> get props => [user, incomes, spendings, savings];
}
