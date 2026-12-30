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
      'All',
    ]);
  });
}
