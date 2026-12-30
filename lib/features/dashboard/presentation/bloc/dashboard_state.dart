import 'package:equatable/equatable.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

/// Status of the dashboard fetch (Started / Refreshed). Mutations never change
/// it; they report through [DashboardState.action].
enum DashboardStatus { initial, loading, ready, failure }

/// What a one-shot [DashboardAction] reports.
///
/// [pending] is emitted when a change starts (show a loading dialog); every
/// other kind ends that change.
enum DashboardActionKind {
  pending,
  added,
  updated,
  deleted,
  contributed,
  failed,
}

/// Which list a [DashboardAction] is about.
enum DashboardActionScope { income, spending, saving, contribution }

/// A one-shot result of a change. Each one has a new, increasing [id], so a
/// listener fires once per action:
/// `listenWhen: (p, c) => p.action?.id != c.action?.id`.
class DashboardAction extends Equatable {
  final int id;
  final DashboardActionKind kind;
  final DashboardActionScope scope;
  final String message;

  const DashboardAction({
    required this.id,
    required this.kind,
    required this.scope,
    required this.message,
  });

  bool get isPending => kind == DashboardActionKind.pending;
  bool get isFailure => kind == DashboardActionKind.failed;

  @override
  List<Object?> get props => [id, kind, scope, message];
}

class DashboardState extends Equatable {
  final DashboardStatus status;

  /// `null` until the first successful fetch.
  final UserEntity? user;

  /// Newest first (by `date`).
  final List<IncomeEntity> incomes;

  /// Newest first (by `date`).
  final List<SpendingEntity> spendings;

  /// Earliest deadline first.
  final List<SavingEntity> savings;

  /// Message of the last failed fetch; `null` after a successful one.
  final String? loadError;

  /// Last change result; `null` until the first change.
  final DashboardAction? action;

  const DashboardState({
    this.status = DashboardStatus.initial,
    this.user,
    this.incomes = const [],
    this.spendings = const [],
    this.savings = const [],
    this.loadError,
    this.action,
  });

  /// True once a fetch has succeeded, so the lists are real data (possibly
  /// empty) rather than placeholders.
  bool get hasData => user != null;

  bool get isLoading => status == DashboardStatus.loading;

  /// All-time income minus spending. Savings are not subtracted.
  double get totalBalance => totalIncome - totalSpending;

  double get totalIncome => _sum(incomes.map((e) => e.amount));

  double get totalSpending => _sum(spendings.map((e) => e.amount));

  /// Sum of `savedAmount` across all goals.
  double get totalSaved => _sum(savings.map((e) => e.savedAmount));

  /// Income dated in the current calendar month (local time).
  double get monthIncome => monthIncomeAt(DateTime.now());

  /// Spending dated in the current calendar month (local time).
  double get monthSpending => monthSpendingAt(DateTime.now());

  /// Income dated in the calendar month (local time) that contains [now].
  double monthIncomeAt(DateTime now) =>
      _sum(incomes.where((e) => _sameMonth(e.date, now)).map((e) => e.amount));

  /// Spending dated in the calendar month (local time) that contains [now].
  double monthSpendingAt(DateTime now) => _sum(
    spendings.where((e) => _sameMonth(e.date, now)).map((e) => e.amount),
  );

  /// The [n] most recent incomes.
  List<IncomeEntity> recentIncomes([int n = 5]) => incomes.take(n).toList();

  /// The [n] most recent spendings.
  List<SpendingEntity> recentSpendings([int n = 5]) =>
      spendings.take(n).toList();

  static double _sum(Iterable<double> values) =>
      values.fold<double>(0, (sum, v) => sum + v);

  static bool _sameMonth(DateTime date, DateTime now) {
    final d = date.toLocal();
    final n = now.toLocal();
    return d.year == n.year && d.month == n.month;
  }

  /// [loadError] and [action] are wrapped in functions so they can be set to
  /// `null`: `copyWith(loadError: () => null)`.
  DashboardState copyWith({
    DashboardStatus? status,
    UserEntity? user,
    List<IncomeEntity>? incomes,
    List<SpendingEntity>? spendings,
    List<SavingEntity>? savings,
    String? Function()? loadError,
    DashboardAction? Function()? action,
  }) {
    return DashboardState(
      status: status ?? this.status,
      user: user ?? this.user,
      incomes: incomes ?? this.incomes,
      spendings: spendings ?? this.spendings,
      savings: savings ?? this.savings,
      loadError: loadError != null ? loadError() : this.loadError,
      action: action != null ? action() : this.action,
    );
  }

  @override
  List<Object?> get props => [
    status,
    user,
    incomes,
    spendings,
    savings,
    loadError,
    action,
  ];
}
