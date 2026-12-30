import 'package:equatable/equatable.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

abstract class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object?> get props => [];
}

/// A full fetch of the dashboard. Started and Refreshed share one droppable
/// handler, so a fetch sent while another is running is ignored.
abstract class DashboardFetchEvent extends DashboardEvent {
  const DashboardFetchEvent();
}

/// First fetch after sign-in (sent by the authenticated shell).
class DashboardStarted extends DashboardFetchEvent {
  const DashboardStarted();
}

/// Pull-to-refresh or Retry. Keeps the current data visible while loading.
class DashboardRefreshed extends DashboardFetchEvent {
  const DashboardRefreshed();
}

/// A change to one list. All changes share one sequential handler, so they
/// run one at a time in the order they were sent.
abstract class DashboardMutationEvent extends DashboardEvent {
  const DashboardMutationEvent();
}

// INCOMES
class AddIncomeRequested extends DashboardMutationEvent {
  final IncomeEntity entity;

  const AddIncomeRequested({required this.entity});

  @override
  List<Object?> get props => [entity];
}

class UpdateIncomeRequested extends DashboardMutationEvent {
  /// Must have an `id`.
  final IncomeEntity entity;

  const UpdateIncomeRequested({required this.entity});

  @override
  List<Object?> get props => [entity];
}

class DeleteIncomeRequested extends DashboardMutationEvent {
  final String id;

  const DeleteIncomeRequested({required this.id});

  @override
  List<Object?> get props => [id];
}

// SPENDINGS
class AddSpendingRequested extends DashboardMutationEvent {
  final SpendingEntity entity;

  const AddSpendingRequested({required this.entity});

  @override
  List<Object?> get props => [entity];
}

class UpdateSpendingRequested extends DashboardMutationEvent {
  /// Must have an `id`.
  final SpendingEntity entity;

  const UpdateSpendingRequested({required this.entity});

  @override
  List<Object?> get props => [entity];
}

class DeleteSpendingRequested extends DashboardMutationEvent {
  final String id;

  const DeleteSpendingRequested({required this.id});

  @override
  List<Object?> get props => [id];
}

// SAVINGS
class AddSavingRequested extends DashboardMutationEvent {
  final SavingEntity entity;

  const AddSavingRequested({required this.entity});

  @override
  List<Object?> get props => [entity];
}

class UpdateSavingRequested extends DashboardMutationEvent {
  /// Must have an `id`. `savedAmount` is ignored by the server; use
  /// [SavingContributed] to change it.
  final SavingEntity entity;

  const UpdateSavingRequested({required this.entity});

  @override
  List<Object?> get props => [entity];
}

class DeleteSavingRequested extends DashboardMutationEvent {
  final String id;

  const DeleteSavingRequested({required this.id});

  @override
  List<Object?> get props => [id];
}

/// A deposit (positive [amount]) or withdrawal (negative [amount]) against a
/// savings goal. The goal is replaced with the one the server returns.
class SavingContributed extends DashboardMutationEvent {
  final String savingId;
  final double amount;
  final DateTime date;
  final String? note;

  const SavingContributed({
    required this.savingId,
    required this.amount,
    required this.date,
    this.note,
  });

  @override
  List<Object?> get props => [savingId, amount, date, note];
}

/// The profile changed elsewhere (e.g. Edit Profile); keeps the name on Home
/// in sync without a refetch.
class UserUpdated extends DashboardEvent {
  final UserEntity user;

  const UserUpdated(this.user);

  @override
  List<Object?> get props => [user];
}
