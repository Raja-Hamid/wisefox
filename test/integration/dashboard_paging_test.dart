@Tags(['integration'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';

import '../helpers/live_supabase.dart';

/// PostgREST cuts every response at `max_rows` (1000 in supabase/config.toml).
/// A throwaway user with more rows than that must still get all of them, or
/// the balance and statistics, which the app sums itself, come out too low.
void main() {
  test('lists longer than max_rows load completely and in order', () async {
    const spendingCount = 2005;
    const incomeCount = 1000;
    final client = buildLiveClient();
    addTearDown(client.dispose);
    await client.auth.signUp(
      email: 'paging+${DateTime.now().microsecondsSinceEpoch}@wisefox.test',
      password: 'password123',
      data: {'first_name': 'Paging', 'last_name': 'Test'},
    );
    addTearDown(() => client.rpc('delete_my_account'));

    // Only 7 distinct dates, so pages are cut in the middle of equal dates.
    String date(int i) =>
        DateTime.utc(2026, 1, 1 + i % 7, 12).toIso8601String();
    await client.from('spendings').insert([
      for (var i = 0; i < spendingCount; i++)
        {
          'category': 'Food',
          'description': 'row $i',
          'amount': 1,
          'date': date(i),
        },
    ]);
    await client.from('incomes').insert([
      for (var i = 0; i < incomeCount; i++)
        {'type': 'Salary', 'amount': 2, 'date': date(i)},
    ]);

    final data =
        await DashboardRemoteDataSourceImpl(
          supabaseClient: client,
        ).getDashboardData();

    expect(data.spendings.map((s) => s.id).toSet(), hasLength(spendingCount));
    expect(data.spendings, hasLength(spendingCount));
    expect(data.incomes.map((i) => i.id).toSet(), hasLength(incomeCount));
    expect(data.totalSpending, spendingCount);
    expect(data.totalIncome, incomeCount * 2);
    for (var i = 1; i < data.spendings.length; i++) {
      expect(
        data.spendings[i].date.isAfter(data.spendings[i - 1].date),
        isFalse,
      );
    }
  });
}
