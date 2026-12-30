import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/dashboard/data/models/dashboard_model.dart';
import 'package:wisefox/features/dashboard/data/models/income_model.dart';
import 'package:wisefox/features/dashboard/data/models/saving_contribution_model.dart';
import 'package:wisefox/features/dashboard/data/models/saving_model.dart';
import 'package:wisefox/features/dashboard/data/models/spending_model.dart';

/// Every method throws [ServerException] with a user-facing message on
/// failure (see `guardRemote`). Add and update return the row as saved by the
/// database. Delete returns the id of the deleted row and throws
/// `ServerException('Not found')` when no row was deleted (missing, or owned
/// by someone else).
abstract interface class DashboardRemoteDataSource {
  Future<DashboardModel> getDashboardData();

  //SAVINGS
  Future<List<SavingModel>> getSavings();
  Future<SavingModel> addSaving({required SavingModel saving});
  Future<SavingModel> updateSaving({required SavingModel saving});
  Future<String> deleteSaving({required String id});

  //SAVING CONTRIBUTIONS
  Future<List<SavingContributionModel>> getContributions({
    required String savingId,
  });

  /// Deposits (positive [amount]) or withdraws (negative [amount]) through the
  /// `add_saving_contribution` RPC and returns the updated goal.
  Future<SavingModel> addContribution({
    required String savingId,
    required double amount,
    required DateTime date,
    String? note,
  });

  //SPENDINGS
  Future<List<SpendingModel>> getSpendings();
  Future<SpendingModel> addSpending({required SpendingModel spending});
  Future<SpendingModel> updateSpending({required SpendingModel spending});
  Future<String> deleteSpending({required String id});

  //INCOMES
  Future<List<IncomeModel>> getIncomes();
  Future<IncomeModel> addIncome({required IncomeModel income});
  Future<IncomeModel> updateIncome({required IncomeModel income});
  Future<String> deleteIncome({required String id});
}

class DashboardRemoteDataSourceImpl implements DashboardRemoteDataSource {
  final SupabaseClient supabaseClient;

  DashboardRemoteDataSourceImpl({required this.supabaseClient});

  static const _incomes = 'incomes';
  static const _spendings = 'spendings';
  static const _savings = 'savings';
  static const _contributions = 'saving_contributions';

  /// Id of the signed-in user.
  String get _uid {
    final user = supabaseClient.auth.currentUser;
    if (user == null) {
      throw const ServerException(message: 'You are signed out');
    }
    return user.id;
  }

  void _ensureSignedIn() => _uid;

  String _requireId(String? id) {
    if (id == null || id.isEmpty) {
      throw const ServerException(message: ErrorMessages.notFound);
    }
    return id;
  }

  // ---------------------------------------------------------------------------
  // Dashboard
  // ---------------------------------------------------------------------------

  @override
  Future<DashboardModel> getDashboardData() => guardRemote(() async {
    final uid = _uid;
    final results = await Future.wait<dynamic>([
      supabaseClient.from('profiles').select().eq('id', uid).single(),
      _selectIncomes(uid),
      _selectSpendings(uid),
      _selectSavings(uid),
    ]);

    return DashboardModel.fromSupabase(
      userData: results[0] as Map<String, dynamic>,
      incomeData: results[1] as List<Map<String, dynamic>>,
      spendingData: results[2] as List<Map<String, dynamic>>,
      savingData: results[3] as List<Map<String, dynamic>>,
    );
  });

  Future<List<Map<String, dynamic>>> _selectIncomes(String uid) => _selectAll(
    () => supabaseClient.from(_incomes).select().eq('user_id', uid),
    orderBy: 'date',
  );

  Future<List<Map<String, dynamic>>> _selectSpendings(String uid) => _selectAll(
    () => supabaseClient.from(_spendings).select().eq('user_id', uid),
    orderBy: 'date',
  );

  Future<List<Map<String, dynamic>>> _selectSavings(String uid) => _selectAll(
    () => supabaseClient.from(_savings).select().eq('user_id', uid),
    orderBy: 'deadline',
    ascending: true,
  );

  /// Rows asked for per request. The server may return fewer (`max_rows` in
  /// `supabase/config.toml`), so [_selectAll] never relies on a full page.
  static const _pageSize = 1000;

  /// Every row of [query], sorted by [orderBy], however many requests that
  /// takes: PostgREST silently cuts a response at its `max_rows`. The first
  /// page also asks for the total, so a list that fits needs one request.
  ///
  /// `id` breaks ties, so rows with equal [orderBy] values keep their place
  /// from one page to the next. A row pushed onto the next page by an insert
  /// between two requests is only kept once.
  Future<List<Map<String, dynamic>>> _selectAll(
    PostgrestFilterBuilder<List<Map<String, dynamic>>> Function() query, {
    required String orderBy,
    bool ascending = false,
  }) async {
    PostgrestTransformBuilder<List<Map<String, dynamic>>> page(int from) =>
        query()
            .order(orderBy, ascending: ascending)
            .order('id', ascending: true)
            .range(from, from + _pageSize - 1);

    final first = await page(0).count(CountOption.exact);
    if (first.data.length >= first.count) return first.data;

    final rowsById = {for (final row in first.data) row['id']: row};
    var fetched = first.data.length;
    while (fetched < first.count) {
      final rows = await page(fetched);
      if (rows.isEmpty) break;
      for (final row in rows) {
        rowsById.putIfAbsent(row['id'], () => row);
      }
      fetched += rows.length;
    }
    return rowsById.values.toList();
  }

  /// Deletes the caller's row [id] from [table] and returns the id, or throws
  /// "Not found" when nothing was deleted.
  Future<String> _delete(String table, String id) async {
    final rows = await supabaseClient
        .from(table)
        .delete()
        .eq('id', id)
        .eq('user_id', _uid)
        .select('id');
    if (rows.isEmpty) {
      throw const ServerException(message: ErrorMessages.notFound);
    }
    return rows.first['id'] as String;
  }

  // ---------------------------------------------------------------------------
  // Incomes
  // ---------------------------------------------------------------------------

  @override
  Future<List<IncomeModel>> getIncomes() => guardRemote(() async {
    final rows = await _selectIncomes(_uid);
    return rows
        .map((row) => IncomeModel.fromSupabase(incomeData: row))
        .toList();
  });

  @override
  Future<IncomeModel> addIncome({required IncomeModel income}) =>
      guardRemote(() async {
        _ensureSignedIn();
        final row =
            await supabaseClient
                .from(_incomes)
                .insert(income.toInsertJson())
                .select()
                .single();
        return IncomeModel.fromSupabase(incomeData: row);
      });

  @override
  Future<IncomeModel> updateIncome({required IncomeModel income}) =>
      guardRemote(() async {
        final row =
            await supabaseClient
                .from(_incomes)
                .update(income.toUpdateJson())
                .eq('id', _requireId(income.id))
                .eq('user_id', _uid)
                .select()
                .single();
        return IncomeModel.fromSupabase(incomeData: row);
      });

  @override
  Future<String> deleteIncome({required String id}) =>
      guardRemote(() => _delete(_incomes, _requireId(id)));

  // ---------------------------------------------------------------------------
  // Spendings
  // ---------------------------------------------------------------------------

  @override
  Future<List<SpendingModel>> getSpendings() => guardRemote(() async {
    final rows = await _selectSpendings(_uid);
    return rows
        .map((row) => SpendingModel.fromSupabase(spendingData: row))
        .toList();
  });

  @override
  Future<SpendingModel> addSpending({required SpendingModel spending}) =>
      guardRemote(() async {
        _ensureSignedIn();
        final row =
            await supabaseClient
                .from(_spendings)
                .insert(spending.toInsertJson())
                .select()
                .single();
        return SpendingModel.fromSupabase(spendingData: row);
      });

  @override
  Future<SpendingModel> updateSpending({required SpendingModel spending}) =>
      guardRemote(() async {
        final row =
            await supabaseClient
                .from(_spendings)
                .update(spending.toUpdateJson())
                .eq('id', _requireId(spending.id))
                .eq('user_id', _uid)
                .select()
                .single();
        return SpendingModel.fromSupabase(spendingData: row);
      });

  @override
  Future<String> deleteSpending({required String id}) =>
      guardRemote(() => _delete(_spendings, _requireId(id)));

  // ---------------------------------------------------------------------------
  // Savings
  // ---------------------------------------------------------------------------

  @override
  Future<List<SavingModel>> getSavings() => guardRemote(() async {
    final rows = await _selectSavings(_uid);
    return rows
        .map((row) => SavingModel.fromSupabase(savingData: row))
        .toList();
  });

  @override
  Future<SavingModel> addSaving({required SavingModel saving}) =>
      guardRemote(() async {
        _ensureSignedIn();
        final row =
            await supabaseClient
                .from(_savings)
                .insert(saving.toInsertJson())
                .select()
                .single();
        return SavingModel.fromSupabase(savingData: row);
      });

  @override
  Future<SavingModel> updateSaving({required SavingModel saving}) =>
      guardRemote(() async {
        final row =
            await supabaseClient
                .from(_savings)
                .update(saving.toUpdateJson())
                .eq('id', _requireId(saving.id))
                .eq('user_id', _uid)
                .select()
                .single();
        return SavingModel.fromSupabase(savingData: row);
      });

  @override
  Future<String> deleteSaving({required String id}) =>
      guardRemote(() => _delete(_savings, _requireId(id)));

  // ---------------------------------------------------------------------------
  // Saving contributions
  // ---------------------------------------------------------------------------

  @override
  Future<List<SavingContributionModel>> getContributions({
    required String savingId,
  }) => guardRemote(() async {
    final id = _requireId(savingId);
    final uid = _uid;
    final rows = await _selectAll(
      () => supabaseClient
          .from(_contributions)
          .select()
          .eq('saving_id', id)
          .eq('user_id', uid),
      orderBy: 'date',
    );
    return rows
        .map(
          (row) => SavingContributionModel.fromSupabase(contributionData: row),
        )
        .toList();
  });

  @override
  Future<SavingModel> addContribution({
    required String savingId,
    required double amount,
    required DateTime date,
    String? note,
  }) => guardRemote(() async {
    _ensureSignedIn();
    final params =
        SavingContributionModel(
          savingId: _requireId(savingId),
          amount: amount,
          date: date,
          note: note,
        ).toRpcParams();
    final result = await supabaseClient.rpc(
      'add_saving_contribution',
      params: params,
    );
    // The RPC returns one `savings` row as a JSON object.
    final row = result is List ? result.single : result;
    return SavingModel.fromSupabase(
      savingData: Map<String, dynamic>.from(row as Map),
    );
  });
}
