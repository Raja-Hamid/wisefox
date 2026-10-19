import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_contribution_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_spending_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_spending_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_dashboard_data.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_spending_use_case.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/utils/contribution_messages.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final FetchDashboardDataUseCase fetchDashboardDataUseCase;
  final AddIncomeUseCase addIncomeUseCase;
  final UpdateIncomeUseCase updateIncomeUseCase;
  final DeleteIncomeUseCase deleteIncomeUseCase;
  final AddSpendingUseCase addSpendingUseCase;
  final UpdateSpendingUseCase updateSpendingUseCase;
  final DeleteSpendingUseCase deleteSpendingUseCase;
  final AddSavingUseCase addSavingUseCase;
  final UpdateSavingUseCase updateSavingUseCase;
  final DeleteSavingUseCase deleteSavingUseCase;
  final AddContributionUseCase addContributionUseCase;

  /// Source of [DashboardAction.id]; only ever increases.
  int _actionId = 0;

  /// Bumped each time a mutation's result is patched into the state. Fetches
  /// and mutations run in separate handlers, so a fetch compares it before
  /// and after its request to tell whether its snapshot is older than a
  /// change the user already saw.
  int _mutationsApplied = 0;

  /// Bumped on every [UserUpdated]; [_latestUser] is the newest one.
  int _userUpdates = 0;
  UserEntity? _latestUser;

  /// How many times one fetch event re-requests the data because mutations
  /// landed while it was in flight.
  static const _maxFetchAttempts = 3;

  DashboardBloc({
    required this.fetchDashboardDataUseCase,
    required this.addIncomeUseCase,
    required this.updateIncomeUseCase,
    required this.deleteIncomeUseCase,
    required this.addSpendingUseCase,
    required this.updateSpendingUseCase,
    required this.deleteSpendingUseCase,
    required this.addSavingUseCase,
    required this.updateSavingUseCase,
    required this.deleteSavingUseCase,
    required this.addContributionUseCase,
  }) : super(const DashboardState()) {
    on<DashboardFetchEvent>(_onFetch, transformer: droppable());
    on<DashboardMutationEvent>(_onMutation, transformer: sequential());
    on<UserUpdated>(_onUserUpdated);
  }

  Future<void> _onFetch(
    DashboardFetchEvent event,
    Emitter<DashboardState> emit,
  ) async {
    emit(state.copyWith(status: DashboardStatus.loading));
    for (var attempt = 1; ; attempt++) {
      final mutationsBefore = _mutationsApplied;
      final userUpdatesBefore = _userUpdates;
      final result = await fetchDashboardDataUseCase(NoParams());
      // A mutation finished while this request was in flight, so the
      // snapshot may predate it (the added row missing, a deleted row back).
      final stale = _mutationsApplied != mutationsBefore;
      if (stale && result.isRight() && attempt < _maxFetchAttempts) continue;
      final user = _userUpdates != userUpdatesBefore ? _latestUser : null;
      result.fold(
        (failure) => emit(
          state.copyWith(
            status: DashboardStatus.failure,
            loadError: () => failure.displayMessage,
          ),
        ),
        (data) => emit(
          stale
              // Still racing after several tries: keep the patched lists
              // rather than overwrite them with an older snapshot.
              ? state.copyWith(
                status: DashboardStatus.ready,
                user: user ?? state.user ?? data.user,
                loadError: () => null,
              )
              : state.copyWith(
                status: DashboardStatus.ready,
                user: user ?? data.user,
                incomes: _sortedIncomes(data.incomes),
                spendings: _sortedSpendings(data.spendings),
                savings: _sortedSavings(data.savings),
                loadError: () => null,
              ),
        ),
      );
      return;
    }
  }

  void _onUserUpdated(UserUpdated event, Emitter<DashboardState> emit) {
    // Remembered even before the first load, so a fetch in flight doesn't
    // put an older name back.
    _userUpdates++;
    _latestUser = event.user;
    // Before the first load the user doubles as the "data arrived" flag
    // (hasData), so a profile that loads first must not make Home render
    // empty lists. The dashboard fetch brings its own user.
    if (state.user == null) return;
    emit(state.copyWith(user: event.user));
  }

  Future<void> _onMutation(
    DashboardMutationEvent event,
    Emitter<DashboardState> emit,
  ) {
    switch (event) {
      // INCOMES
      case AddIncomeRequested(:final entity):
        return _run<IncomeEntity>(
          emit,
          scope: DashboardActionScope.income,
          kind: DashboardActionKind.added,
          pendingMessage: 'Adding income',
          successMessage: 'Income added',
          request: () => addIncomeUseCase(entity),
          apply: (s, row) => s.copyWith(incomes: _upsertIncome(s.incomes, row)),
        );
      case UpdateIncomeRequested(:final entity):
        return _run<IncomeEntity>(
          emit,
          scope: DashboardActionScope.income,
          kind: DashboardActionKind.updated,
          pendingMessage: 'Updating income',
          successMessage: 'Income updated',
          request: () => updateIncomeUseCase(entity),
          apply: (s, row) => s.copyWith(incomes: _upsertIncome(s.incomes, row)),
        );
      case DeleteIncomeRequested(:final id):
        return _run<String>(
          emit,
          scope: DashboardActionScope.income,
          kind: DashboardActionKind.deleted,
          pendingMessage: 'Deleting income',
          successMessage: 'Income deleted',
          request: () => deleteIncomeUseCase(id),
          apply:
              (s, deletedId) => s.copyWith(
                incomes: s.incomes.where((e) => e.id != deletedId).toList(),
              ),
        );

      // SPENDINGS
      case AddSpendingRequested(:final entity):
        return _run<SpendingEntity>(
          emit,
          scope: DashboardActionScope.spending,
          kind: DashboardActionKind.added,
          pendingMessage: 'Adding spending',
          successMessage: 'Spending added',
          request: () => addSpendingUseCase(entity),
          apply:
              (s, row) =>
                  s.copyWith(spendings: _upsertSpending(s.spendings, row)),
        );
      case UpdateSpendingRequested(:final entity):
        return _run<SpendingEntity>(
          emit,
          scope: DashboardActionScope.spending,
          kind: DashboardActionKind.updated,
          pendingMessage: 'Updating spending',
          successMessage: 'Spending updated',
          request: () => updateSpendingUseCase(entity),
          apply:
              (s, row) =>
                  s.copyWith(spendings: _upsertSpending(s.spendings, row)),
        );
      case DeleteSpendingRequested(:final id):
        return _run<String>(
          emit,
          scope: DashboardActionScope.spending,
          kind: DashboardActionKind.deleted,
          pendingMessage: 'Deleting spending',
          successMessage: 'Spending deleted',
          request: () => deleteSpendingUseCase(id),
          apply:
              (s, deletedId) => s.copyWith(
                spendings: s.spendings.where((e) => e.id != deletedId).toList(),
              ),
        );

      // SAVINGS
      case AddSavingRequested(:final entity):
        return _run<SavingEntity>(
          emit,
          scope: DashboardActionScope.saving,
          kind: DashboardActionKind.added,
          pendingMessage: 'Adding saving',
          successMessage: 'Saving added',
          request: () => addSavingUseCase(entity),
          apply: (s, row) => s.copyWith(savings: _upsertSaving(s.savings, row)),
        );
      case UpdateSavingRequested(:final entity):
        return _run<SavingEntity>(
          emit,
          scope: DashboardActionScope.saving,
          kind: DashboardActionKind.updated,
          pendingMessage: 'Updating saving',
          successMessage: 'Saving updated',
          request: () => updateSavingUseCase(entity),
          apply: (s, row) => s.copyWith(savings: _upsertSaving(s.savings, row)),
        );
      case DeleteSavingRequested(:final id):
        return _run<String>(
          emit,
          scope: DashboardActionScope.saving,
          kind: DashboardActionKind.deleted,
          pendingMessage: 'Deleting saving',
          successMessage: 'Saving deleted',
          request: () => deleteSavingUseCase(id),
          apply:
              (s, deletedId) => s.copyWith(
                savings: s.savings.where((e) => e.id != deletedId).toList(),
              ),
        );
      case SavingContributed():
        final isWithdrawal = event.amount < 0;
        return _run<SavingEntity>(
          emit,
          scope: DashboardActionScope.contribution,
          kind: DashboardActionKind.contributed,
          pendingMessage: isWithdrawal ? 'Withdrawing' : 'Adding to saving',
          successMessage: isWithdrawal ? 'Withdrawal saved' : 'Amount added',
          request:
              () => addContributionUseCase(
                AddContributionParams(
                  savingId: event.savingId,
                  amount: event.amount,
                  date: event.date,
                  note: event.note,
                ),
              ),
          apply: (s, row) => s.copyWith(savings: _upsertSaving(s.savings, row)),
          failureMessage:
              (message) => contributionFailureMessage(
                message,
                currency: state.user?.currency ?? 'PKR',
              ),
        );
      default:
        throw UnimplementedError('Unhandled dashboard event: $event');
    }
  }

  /// Emits a `pending` action, runs [request], then either patches the state
  /// with [apply] and emits a [kind] action, or emits a `failed` action and
  /// leaves the data untouched. [failureMessage], when given, rewrites the
  /// failure's message.
  Future<void> _run<T>(
    Emitter<DashboardState> emit, {
    required DashboardActionScope scope,
    required DashboardActionKind kind,
    required String pendingMessage,
    required String successMessage,
    required Future<Either<Failure, T>> Function() request,
    required DashboardState Function(DashboardState state, T value) apply,
    String Function(String message)? failureMessage,
  }) async {
    emit(
      state.copyWith(
        action:
            () => _action(DashboardActionKind.pending, scope, pendingMessage),
      ),
    );
    final result = await request();
    result.fold(
      (failure) => emit(
        state.copyWith(
          action:
              () => _action(
                DashboardActionKind.failed,
                scope,
                failureMessage == null
                    ? failure.displayMessage
                    : failureMessage(failure.displayMessage),
              ),
        ),
      ),
      (value) {
        _mutationsApplied++;
        emit(
          apply(
            state,
            value,
          ).copyWith(action: () => _action(kind, scope, successMessage)),
        );
      },
    );
  }

  DashboardAction _action(
    DashboardActionKind kind,
    DashboardActionScope scope,
    String message,
  ) => DashboardAction(
    id: ++_actionId,
    kind: kind,
    scope: scope,
    message: message,
  );

  // Sorting / patching. Incomes and spendings are newest first; savings are
  // earliest deadline first. A new row goes before existing rows with the same
  // key, so the latest entry shows on top.

  static List<IncomeEntity> _sortedIncomes(List<IncomeEntity> list) =>
      [...list]..sort((a, b) => b.date.compareTo(a.date));

  static List<SpendingEntity> _sortedSpendings(List<SpendingEntity> list) =>
      [...list]..sort((a, b) => b.date.compareTo(a.date));

  static List<SavingEntity> _sortedSavings(List<SavingEntity> list) =>
      [...list]..sort((a, b) => a.deadline.compareTo(b.deadline));

  static List<IncomeEntity> _upsertIncome(
    List<IncomeEntity> list,
    IncomeEntity row,
  ) => _insertSorted(
    list.where((e) => row.id == null || e.id != row.id).toList(),
    row,
    (e) => !e.date.isAfter(row.date),
  );

  static List<SpendingEntity> _upsertSpending(
    List<SpendingEntity> list,
    SpendingEntity row,
  ) => _insertSorted(
    list.where((e) => row.id == null || e.id != row.id).toList(),
    row,
    (e) => !e.date.isAfter(row.date),
  );

  static List<SavingEntity> _upsertSaving(
    List<SavingEntity> list,
    SavingEntity row,
  ) => _insertSorted(
    list.where((e) => row.id == null || e.id != row.id).toList(),
    row,
    (e) => !e.deadline.isBefore(row.deadline),
  );

  /// Inserts [row] before the first element for which [goesBefore] is true.
  static List<T> _insertSorted<T>(
    List<T> list,
    T row,
    bool Function(T existing) goesBefore,
  ) {
    final index = list.indexWhere(goesBefore);
    return list..insert(index == -1 ? list.length : index, row);
  }
}
