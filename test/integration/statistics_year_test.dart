@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';

import '../helpers/live_supabase.dart';

/// The IANA name of this machine's time zone (`TZ`, else the target of
/// `/etc/localtime`, else `UTC` when the process runs at offset 0), or null
/// when it can't be told.
String? _localZoneName() {
  final tz = Platform.environment['TZ'];
  if (tz != null && tz.isNotEmpty) {
    return tz.startsWith(':') ? tz.substring(1) : tz;
  }
  try {
    final target = File('/etc/localtime').resolveSymbolicLinksSync();
    final i = target.indexOf('zoneinfo/');
    if (i >= 0) return target.substring(i + 'zoneinfo/'.length);
  } on FileSystemException {
    // Fall through.
  }
  final offsetZero =
      DateTime(2026, 1, 15).timeZoneOffset == Duration.zero &&
      DateTime(2026, 7, 15).timeZoneOffset == Duration.zero;
  return offsetZero ? 'UTC' : null;
}

/// Runs [sql] in the `supabase_db_wisefox` container and returns its rows,
/// one `|`-separated line each.
Future<List<String>> _psql(String sql) async {
  final result = await Process.run('docker', [
    'exec',
    'supabase_db_wisefox',
    'psql',
    '-U',
    'postgres',
    '-tAc',
    sql,
  ]);
  if (result.exitCode != 0) fail('psql failed: ${result.stderr}');
  return (result.stdout as String)
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
}

void main() {
  late SupabaseClient client;
  late DashboardRemoteDataSourceImpl dataSource;

  setUpAll(() async {
    client = await signIn('demo@wisefox.test', 'password123');
    dataSource = DashboardRemoteDataSourceImpl(supabaseClient: client);
  });

  tearDownAll(() => client.dispose());

  // The database is the independent check: it groups the rows by month in
  // the zone this process runs in, so the test never re-implements the
  // aggregator's own bucketing.
  test('year buckets for the demo user match the database grouped by '
      'local month', () async {
    final now = DateTime.now();
    final data = await dataSource.getDashboardData();
    final rawSpendings = await client.from('spendings').select('amount, date');
    final rawIncomes = await client.from('incomes').select('amount, date');
    expect(rawSpendings, hasLength(data.spendings.length));
    expect(rawIncomes, hasLength(data.incomes.length));

    final zone = _localZoneName();
    if (zone == null) {
      fail(
        "Can't tell this machine's time zone (no TZ and /etc/localtime is "
        'not a zoneinfo link), so the database grouping would be in the '
        'wrong zone. Rerun with TZ=<IANA zone>, e.g. TZ=Asia/Karachi.',
      );
    }
    final uid = client.auth.currentUser!.id;
    Future<List<double>> fromDb(String table, int year) async {
      final sums = List<double>.filled(12, 0);
      final lines = await _psql('''
        select extract(month from date_trunc('month', date at time zone '$zone'))::int,
               sum(amount)
        from $table
        where user_id = '$uid'
          and extract(year from date at time zone '$zone') = $year
        group by 1 order by 1
      ''');
      for (final line in lines) {
        final p = line.split('|');
        sums[int.parse(p[0]) - 1] = double.parse(p[1]);
      }
      return sums;
    }

    var seen = 0.0;
    // The seed covers the last six months, so it may reach into last year.
    for (final year in [now.year - 1, now.year]) {
      final period = StatsPeriod.containing(
        StatsPeriodKind.year,
        DateTime(year, 6),
      );
      final spent = spendingBuckets(data.spendings, period);
      final earned = incomeBuckets(data.incomes, period);
      expect(spent, hasLength(12));
      expect(earned, hasLength(12));

      final dbSpent = await fromDb('spendings', year);
      final dbEarned = await fromDb('incomes', year);
      for (var m = 0; m < 12; m++) {
        final why = '$year-${m + 1}';
        expect(spent[m].amount, closeTo(dbSpent[m], 0.001), reason: why);
        expect(earned[m].amount, closeTo(dbEarned[m], 0.001), reason: why);
        seen += spent[m].amount + earned[m].amount;
      }
      // ignore: avoid_print
      print(
        'Year $year ($zone) spendings: '
        '${[for (final b in spent) b.amount.toStringAsFixed(2)].join(', ')}\n'
        'Year $year ($zone) incomes: '
        '${[for (final b in earned) b.amount.toStringAsFixed(2)].join(', ')}',
      );
    }
    expect(seen, greaterThan(0), reason: 'the seed has no rows');
  });
}
