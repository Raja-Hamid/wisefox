import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/presentation/utils/transaction_period.dart';

void main() {
  final now = DateTime(2026, 3, 15, 10, 30);

  test('This month is the calendar month of now', () {
    const p = TransactionPeriod.thisMonth;
    expect(p.contains(DateTime(2026, 3, 1), now), isTrue);
    expect(p.contains(DateTime(2026, 3, 31, 23, 59), now), isTrue);
    expect(p.contains(DateTime(2026, 2, 28, 23, 59), now), isFalse);
    expect(p.contains(DateTime(2025, 3, 10), now), isFalse);
  });

  test('Last month is the previous calendar month, across a year', () {
    const p = TransactionPeriod.lastMonth;
    expect(p.contains(DateTime(2026, 2, 1), now), isTrue);
    expect(p.contains(DateTime(2026, 2, 28, 23), now), isTrue);
    expect(p.contains(DateTime(2026, 3, 1), now), isFalse);
    expect(p.contains(DateTime(2026, 1, 31), now), isFalse);
    final january = DateTime(2026, 1, 10);
    expect(p.contains(DateTime(2025, 12, 5), january), isTrue);
    expect(p.contains(DateTime(2025, 11, 30), january), isFalse);
  });

  test('Last 3 months is this month and the two before', () {
    const p = TransactionPeriod.last3Months;
    expect(p.contains(DateTime(2026, 1, 1), now), isTrue);
    expect(p.contains(DateTime(2026, 3, 20), now), isTrue);
    expect(p.contains(DateTime(2025, 12, 31, 23), now), isFalse);
  });

  test('This year and All', () {
    expect(
      TransactionPeriod.thisYear.contains(DateTime(2026, 1, 1), now),
      isTrue,
    );
    expect(
      TransactionPeriod.thisYear.contains(DateTime(2025, 12, 31), now),
      isFalse,
    );
    expect(TransactionPeriod.all.contains(DateTime(2001), now), isTrue);
  });

  test('every period has a label', () {
    expect(TransactionPeriod.values.map((p) => p.label), [
      'This month',
      'Last month',
      'Last 3 months',
      'This year',
      'All time',
    ]);
  });

  group('groupByDay', () {
    List<DayGroup<(DateTime, double)>> group(
      List<(DateTime, double)> entries,
    ) => groupByDay(entries, dateOf: (e) => e.$1, amountOf: (e) => e.$2);

    test('keeps the order and totals each local calendar day', () {
      final groups = group([
        (DateTime(2026, 3, 15, 23, 59), 1),
        (DateTime(2026, 3, 15), 2.5),
        (DateTime(2026, 3, 14, 23, 59), 4),
        (DateTime(2026, 2, 14), 8),
        (DateTime(2025, 2, 14), 16),
      ]);
      expect(groups.map((g) => g.day), [
        DateTime(2026, 3, 15),
        DateTime(2026, 3, 14),
        DateTime(2026, 2, 14),
        DateTime(2025, 2, 14),
      ]);
      expect(groups.map((g) => g.total), [3.5, 4, 8, 16]);
      expect(groups.first.entries.map((e) => e.$2), [1, 2.5]);
      expect(group([]), isEmpty);
    });

    test('reads UTC dates as local days', () {
      final late = DateTime(2026, 3, 15, 23, 30);
      final early = DateTime(2026, 3, 15, 0, 30);
      final groups = group([(late.toUtc(), 1), (early.toUtc(), 1)]);
      expect(groups.single.day, DateTime(2026, 3, 15));
    });
  });

  test('day headings name today and yesterday, then the date', () {
    expect(dayHeading(DateTime(2026, 3, 15), now), 'Today');
    expect(dayHeading(DateTime(2026, 3, 14, 23, 59), now), 'Yesterday');
    expect(dayHeading(DateTime(2026, 3, 13), now), 'Friday 13 March');
    expect(dayHeading(DateTime(2025, 12, 28), now), 'Sunday 28 December 2025');
    // Yesterday across a month and a year.
    expect(
      dayHeading(DateTime(2025, 12, 31, 8), DateTime(2026, 1, 1)),
      'Yesterday',
    );
    expect(recentDayName(DateTime(2026, 3, 13), now), isNull);
  });
}
