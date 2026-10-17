@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/dashboard/domain/entities/dashboard_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';

import '../helpers/live_supabase.dart';

/// Runs [sql] against the local database and returns the single text result.
///
/// Uses `psql` on 127.0.0.1:55322 when it is installed, otherwise `psql`
/// inside the `supabase_db_wisefox` container.
Future<String> _sql(String sql) async {
  const url = 'postgresql://postgres:postgres@127.0.0.1:55322/postgres';
  ProcessResult result;
  try {
    result = await Process.run('psql', [url, '-tAc', sql]);
  } on ProcessException {
    result = await Process.run('docker', [
      'exec',
      'supabase_db_wisefox',
      'psql',
      '-U',
      'postgres',
      '-tAc',
      sql,
    ]);
  }
  if (result.exitCode != 0) {
    fail('psql failed: ${result.stderr}');
  }
  return (result.stdout as String).trim();
}

void main() {
  late SupabaseClient client;

  setUpAll(() async {
    client = await signIn('demo@wisefox.test', 'password123');
    await di.reset();
    await init(client: client);
  });

  tearDownAll(() async {
    await di.reset();
    await client.dispose();
  });

  test(
    'Home fetch for the demo user emits the seeded totals (no TypeError)',
    () async {
      final uid = client.auth.currentUser!.id;
      final row = await _sql('''
      select
        (select count(*) from incomes where user_id = '$uid') || '|' ||
        (select coalesce(sum(amount), 0) from incomes where user_id = '$uid') || '|' ||
        (select count(*) from spendings where user_id = '$uid') || '|' ||
        (select coalesce(sum(amount), 0) from spendings where user_id = '$uid') || '|' ||
        (select count(*) from savings where user_id = '$uid') || '|' ||
        (select coalesce(sum(saved_amount), 0) from savings where user_id = '$uid') || '|' ||
        (select coalesce(first_name, '') || ' ' || coalesce(last_name, '') from profiles where id = '$uid')
    ''');
      final p = row.split('|');
      final incomeCount = int.parse(p[0]);
      final incomeSum = double.parse(p[1]);
      final spendingCount = int.parse(p[2]);
      final spendingSum = double.parse(p[3]);
      final savingCount = int.parse(p[4]);
      final savedSum = double.parse(p[5]);
      final name = p[6].trim();

      expect(incomeCount, greaterThan(0));
      expect(spendingCount, greaterThan(0));
      expect(savingCount, greaterThan(0));

      final bloc = di<DashboardBloc>();
      addTearDown(bloc.close);
      bloc.add(FetchDashboardDataRequested());

      final state = await bloc.stream.firstWhere(
        (s) => s is DashboardSuccess || s is DashboardFailure,
      );
      expect(
        state,
        isA<DashboardSuccess<DashboardEntity>>(),
        reason: state is DashboardFailure ? state.error : null,
      );
      final data = (state as DashboardSuccess<DashboardEntity>).entity;

      expect(data.incomes, hasLength(incomeCount));
      expect(data.spendings, hasLength(spendingCount));
      expect(data.savings, hasLength(savingCount));
      expect(data.totalIncome, closeTo(incomeSum, 0.005));
      expect(data.totalSpending, closeTo(spendingSum, 0.005));
      expect(data.totalBalance, closeTo(incomeSum - spendingSum, 0.005));
      expect(data.totalSaved, closeTo(savedSum, 0.005));
      expect(data.userName, name);
    },
  );
}
