import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_contributions_use_case.dart';

enum ContributionsStatus { initial, loading, ready, failure }

/// The contribution history of one savings goal, newest first.
class ContributionsState extends Equatable {
  final ContributionsStatus status;
  final List<SavingContributionEntity> contributions;

  /// Message of the last failed fetch; `null` after a successful one.
  final String? error;

  /// True once a fetch has succeeded, so [contributions] is real data.
  final bool hasData;

  const ContributionsState({
    this.status = ContributionsStatus.initial,
    this.contributions = const [],
    this.error,
    this.hasData = false,
  });

  bool get isLoading => status == ContributionsStatus.loading;

  @override
  List<Object?> get props => [status, contributions, error, hasData];
}

/// Loads a goal's contributions through [FetchContributionsUseCase].
///
/// Created per detail screen (register it as a factory). A failed refresh
/// keeps the list it already has. When loads overlap, only the newest one's
/// result is applied.
class ContributionsCubit extends Cubit<ContributionsState> {
  final FetchContributionsUseCase fetchContributionsUseCase;

  String? _savingId;
  int _request = 0;

  ContributionsCubit({required this.fetchContributionsUseCase})
    : super(const ContributionsState());

  String? get savingId => _savingId;

  /// Loads the history of [savingId].
  Future<void> load(String savingId) {
    _savingId = savingId;
    return _fetch();
  }

  /// Reloads the goal passed to [load]; does nothing before that.
  Future<void> refresh() async {
    if (_savingId == null) return;
    return _fetch();
  }

  Future<void> _fetch() async {
    final request = ++_request;
    final id = _savingId!;
    emit(
      ContributionsState(
        status: ContributionsStatus.loading,
        contributions: state.contributions,
        error: state.error,
        hasData: state.hasData,
      ),
    );
    final result = await fetchContributionsUseCase(id);
    if (isClosed || request != _request) return;
    result.fold(
      (failure) => emit(
        ContributionsState(
          status: ContributionsStatus.failure,
          contributions: state.contributions,
          error: failure.displayMessage,
          hasData: state.hasData,
        ),
      ),
      (list) => emit(
        ContributionsState(
          status: ContributionsStatus.ready,
          contributions: list,
          hasData: true,
        ),
      ),
    );
  }
}
