/// Turns the dashboard's incomes and spendings into the figures the
/// Statistics tab and Home's chart show: calendar periods, chart buckets,
/// category shares and a period summary compared with the period before.
///
/// Everything works in local time. Entry dates come from `parseDate`, which
/// already returns local [DateTime]s; they are still passed through
/// `toLocal()` so a UTC value can never land on the wrong day. Period and
/// bucket bounds are built with the `DateTime(y, m, d)` constructor (local
/// midnight), never by adding a [Duration], so days stay calendar days across
/// daylight-saving changes.
library;

import 'package:equatable/equatable.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

const List<String> _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const List<String> _monthLongNames = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

const List<String> _weekdayNames = [
  'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
];

/// Local midnight of [date]'s calendar day.
DateTime _dayOf(DateTime date) {
  final local = date.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Local midnight [days] calendar days after [day] (negative goes back).
DateTime _addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// Local midnight of the Monday that starts [date]'s week.
DateTime _mondayOf(DateTime date) {
  final day = _dayOf(date);
  return _addDays(day, -(day.weekday - DateTime.monday));
}

/// "13 - 19 Oct 2026", "29 Sep - 5 Oct 2026", "29 Dec 2025 - 4 Jan 2026" or
/// "4 Oct 2026" for the calendar days [first] to [last] (both included).
String dayRangeLabel(DateTime first, DateTime last) {
  final lastText = '${last.day} ${_monthNames[last.month - 1]} ${last.year}';
  if (first.year != last.year) {
    return '${first.day} ${_monthNames[first.month - 1]} ${first.year}'
        ' - $lastText';
  }
  if (first.month != last.month) {
    return '${first.day} ${_monthNames[first.month - 1]} - $lastText';
  }
  if (first.day != last.day) return '${first.day} - $lastText';
  return lastText;
}

/// [amount] rounded to whole cents. Totals are rounded so that float noise
/// (`0.1 + 0.2 - 0.3`) never makes a zero net negative or a zero previous
/// value a tiny divisor.
double _cents(double amount) => (amount * 100).round() / 100;

enum StatsPeriodKind { week, month, year }

/// A calendar week (Monday to Sunday), month or year in local time.
/// [start] is local midnight of the first day (inclusive) and [end] is local
/// midnight of the day after the last one (exclusive).
class StatsPeriod extends Equatable {
  final StatsPeriodKind kind;
  final DateTime start;
  final DateTime end;

  const StatsPeriod._(this.kind, this.start, this.end);

  /// The week, month or year that [now] falls in.
  factory StatsPeriod.containing(StatsPeriodKind kind, DateTime now) {
    final local = now.toLocal();
    switch (kind) {
      case StatsPeriodKind.week:
        final monday = _mondayOf(local);
        return StatsPeriod._(kind, monday, _addDays(monday, 7));
      case StatsPeriodKind.month:
        return StatsPeriod._(
          kind,
          DateTime(local.year, local.month),
          DateTime(local.year, local.month + 1),
        );
      case StatsPeriodKind.year:
        return StatsPeriod._(
          kind,
          DateTime(local.year),
          DateTime(local.year + 1),
        );
    }
  }

  /// The period of the same kind just before this one.
  StatsPeriod get previous => StatsPeriod.containing(kind, _addDays(start, -1));

  /// The period of the same kind just after this one.
  StatsPeriod get next => StatsPeriod.containing(kind, end);

  /// Local midnight of the last day in the period.
  DateTime get lastDay => _addDays(end, -1);

  /// Whether [date] falls in this period (compared in local time).
  bool contains(DateTime date) {
    final local = date.toLocal();
    return !local.isBefore(start) && local.isBefore(end);
  }

  /// "13 - 19 Oct 2026", "29 Sep - 5 Oct 2026", "29 Dec 2025 - 4 Jan 2026",
  /// "October 2026" or "2026".
  String get label {
    switch (kind) {
      case StatsPeriodKind.week:
        return dayRangeLabel(start, lastDay);
      case StatsPeriodKind.month:
        return '${_monthLongNames[start.month - 1]} ${start.year}';
      case StatsPeriodKind.year:
        return '${start.year}';
    }
  }

  @override
  List<Object?> get props => [kind, start, end];
}

/// One bar of a chart: the total of the entries dated in [[start], [end]).
class ChartBucket extends Equatable {
  /// "Mon", "W2" or "Jan".
  final String label;
  final DateTime start;
  final DateTime end;
  final double amount;

  const ChartBucket({
    required this.label,
    required this.start,
    required this.end,
    required this.amount,
  });

  bool contains(DateTime date) {
    final local = date.toLocal();
    return !local.isBefore(start) && local.isBefore(end);
  }

  @override
  List<Object?> get props => [label, start, end, amount];
}

/// Empty buckets for [period]:
/// * week: 7 days, `Mon` to `Sun`
/// * month: Monday-based weeks clipped to the month, `W1` to `W5` (or `W6`
///   when the month touches six calendar weeks; `W1` can be a single day)
/// * year: 12 months, `Jan` to `Dec`
List<ChartBucket> _emptyBuckets(StatsPeriod period) {
  switch (period.kind) {
    case StatsPeriodKind.week:
      return [
        for (var i = 0; i < 7; i++)
          ChartBucket(
            label: _weekdayNames[i],
            start: _addDays(period.start, i),
            end: _addDays(period.start, i + 1),
            amount: 0,
          ),
      ];
    case StatsPeriodKind.month:
      final buckets = <ChartBucket>[];
      var start = period.start;
      while (start.isBefore(period.end)) {
        final nextMonday = _addDays(_mondayOf(start), 7);
        final end = nextMonday.isBefore(period.end) ? nextMonday : period.end;
        buckets.add(
          ChartBucket(
            label: 'W${buckets.length + 1}',
            start: start,
            end: end,
            amount: 0,
          ),
        );
        start = end;
      }
      return buckets;
    case StatsPeriodKind.year:
      return [
        for (var m = 0; m < 12; m++)
          ChartBucket(
            label: _monthNames[m],
            start: DateTime(period.start.year, m + 1),
            end: DateTime(period.start.year, m + 2),
            amount: 0,
          ),
      ];
  }
}

/// Adds each entry's amount to the bucket its date falls in. Entries outside
/// every bucket are ignored.
List<ChartBucket> _fill<T>(
  List<ChartBucket> buckets,
  Iterable<T> entries,
  DateTime Function(T) dateOf,
  double Function(T) amountOf,
) {
  final sums = List<double>.filled(buckets.length, 0);
  for (final entry in entries) {
    final date = dateOf(entry);
    for (var i = 0; i < buckets.length; i++) {
      if (buckets[i].contains(date)) {
        sums[i] += amountOf(entry);
        break;
      }
    }
  }
  return [
    for (var i = 0; i < buckets.length; i++)
      ChartBucket(
        label: buckets[i].label,
        start: buckets[i].start,
        end: buckets[i].end,
        amount: sums[i],
      ),
  ];
}

/// Spending totals per day (week), per week of the month (month) or per
/// month (year), in order. Every bucket is present, with `0` when empty.
List<ChartBucket> spendingBuckets(
  List<SpendingEntity> spendings,
  StatsPeriod period,
) => _fill(_emptyBuckets(period), spendings, (s) => s.date, (s) => s.amount);

/// Income totals, bucketed like [spendingBuckets].
List<ChartBucket> incomeBuckets(
  List<IncomeEntity> incomes,
  StatsPeriod period,
) => _fill(_emptyBuckets(period), incomes, (i) => i.date, (i) => i.amount);

/// One category's part of a period's total.
class CategoryShare<T> extends Equatable {
  final T category;
  final double amount;

  /// Share of the total in percent, rounded to one decimal place. The
  /// shares of one breakdown are whole tenths of a percent that sum to
  /// exactly 1000 tenths, so the values printed to 1 dp total 100 (see
  /// [_shares]; the doubles themselves may differ from 100.0 by float
  /// rounding).
  final double percent;

  const CategoryShare({
    required this.category,
    required this.amount,
    required this.percent,
  });

  @override
  List<Object?> get props => [category, amount, percent];
}

/// Groups by [categoryOf], sorted by amount (largest first; ties keep the
/// enum order). Categories with nothing in [period] are left out, so an
/// empty period gives an empty list.
///
/// Percents use largest-remainder rounding in tenths of a percent: each
/// share is floored to 0.1 %, and the tenths still missing from 1000 go to
/// the shares with the largest remainders. The rounded values therefore sum
/// to exactly 100.0, which is what the UI prints.
List<CategoryShare<C>> _shares<T, C extends Enum>(
  Iterable<T> entries,
  StatsPeriod period,
  DateTime Function(T) dateOf,
  C Function(T) categoryOf,
  double Function(T) amountOf,
) {
  final totals = <C, double>{};
  for (final entry in entries) {
    if (!period.contains(dateOf(entry))) continue;
    final amount = amountOf(entry);
    if (amount <= 0) continue;
    final category = categoryOf(entry);
    totals[category] = (totals[category] ?? 0) + amount;
  }
  if (totals.isEmpty) return const [];

  final sorted =
      totals.entries.toList()..sort((a, b) {
        final byAmount = b.value.compareTo(a.value);
        return byAmount != 0 ? byAmount : a.key.index.compareTo(b.key.index);
      });
  final total = sorted.fold<double>(0, (sum, e) => sum + e.value);

  final exact = [for (final e in sorted) e.value / total * 1000];
  final tenths = [for (final x in exact) x.floor()];
  var missing = 1000 - tenths.fold<int>(0, (sum, t) => sum + t);
  final byRemainder = List<int>.generate(sorted.length, (i) => i)..sort((a, b) {
    final r = (exact[b] - tenths[b]).compareTo(exact[a] - tenths[a]);
    return r != 0 ? r : a.compareTo(b);
  });
  for (final i in byRemainder) {
    if (missing <= 0) break;
    tenths[i]++;
    missing--;
  }

  return [
    for (var i = 0; i < sorted.length; i++)
      CategoryShare<C>(
        category: sorted[i].key,
        amount: sorted[i].value,
        percent: tenths[i] / 10,
      ),
  ];
}

/// Spending in [period] per category, largest first.
List<CategoryShare<SpendingCategory>> spendingByCategory(
  List<SpendingEntity> spendings,
  StatsPeriod period,
) => _shares(
  spendings,
  period,
  (s) => s.date,
  (s) => s.category,
  (s) => s.amount,
);

/// Income in [period] per source, largest first.
List<CategoryShare<IncomeType>> incomeBySource(
  List<IncomeEntity> incomes,
  StatsPeriod period,
) => _shares(incomes, period, (i) => i.date, (i) => i.type, (i) => i.amount);

/// Change from [previous] to [current] in percent of [previous]'s size
/// (`100 -> 150` is `50.0`, `-100 -> -50` is `50.0`). `null` when
/// [previous] is 0, since there is nothing to compare with.
double? percentChange(double current, double previous) {
  if (previous == 0) return null;
  return (current - previous) / previous.abs() * 100;
}

/// The figures of one period (or of the part of it a summary compares
/// with). [income] and [spending] are rounded to whole cents.
class PeriodTotals extends Equatable {
  final double income;
  final double spending;

  /// The largest and smallest single spending, `null` when there is none.
  /// Ties go to the newer entry.
  final SpendingEntity? largestExpense;
  final SpendingEntity? smallestExpense;

  const PeriodTotals({
    required this.income,
    required this.spending,
    this.largestExpense,
    this.smallestExpense,
  });

  /// Income minus spending, in whole cents (so equal totals give exactly 0).
  double get net => _cents(income - spending);

  /// Whether there is no income and no spending.
  bool get isEmpty => income == 0 && spending == 0;

  /// Net as a percent of income (negative when spending exceeds income).
  /// `null` when there is no income.
  double? get savingsRate => income == 0 ? null : net / income * 100;

  @override
  List<Object?> get props => [
    income,
    spending,
    largestExpense,
    smallestExpense,
  ];
}

/// Totals of the entries dated in [[start], [end]) (local time).
PeriodTotals _totalsFor(
  List<IncomeEntity> incomes,
  List<SpendingEntity> spendings,
  DateTime start,
  DateTime end,
) {
  bool inRange(DateTime date) {
    final local = date.toLocal();
    return !local.isBefore(start) && local.isBefore(end);
  }

  var income = 0.0;
  for (final i in incomes) {
    if (inRange(i.date)) income += i.amount;
  }
  var spending = 0.0;
  SpendingEntity? largest;
  SpendingEntity? smallest;
  for (final s in spendings) {
    if (!inRange(s.date)) continue;
    spending += s.amount;
    if (largest == null ||
        s.amount > largest.amount ||
        (s.amount == largest.amount && s.date.isAfter(largest.date))) {
      largest = s;
    }
    if (smallest == null ||
        s.amount < smallest.amount ||
        (s.amount == smallest.amount && s.date.isAfter(smallest.date))) {
      smallest = s;
    }
  }
  return PeriodTotals(
    income: _cents(income),
    spending: _cents(spending),
    largestExpense: largest,
    smallestExpense: smallest,
  );
}

/// The part of [period]'s previous period that a summary compares with:
/// the whole previous period, unless [period] holds [now] (it is still
/// running). Then only the same stretch of the previous period counts, so
/// 1 - 18 Oct is set against 1 - 18 Sep, Monday to Thursday against last
/// Monday to Thursday, and 1 Jan - 18 Oct against the same days a year
/// before. The end is clamped to the previous period's end (31 Mar against
/// all of February) and, for a year, to the same month (29 Feb 2028 against
/// 1 Jan - 28 Feb 2027).
({DateTime start, DateTime end}) comparisonRange(
  StatsPeriod period, [
  DateTime? now,
]) {
  final previous = period.previous;
  final full = (start: previous.start, end: previous.end);
  if (now == null || !period.contains(now)) return full;
  final today = _dayOf(now);
  final DateTime end;
  switch (period.kind) {
    case StatsPeriodKind.week:
    case StatsPeriodKind.month:
      // Calendar days elapsed, today included (counted in UTC, so a DST
      // change can't make a day 23 hours long).
      final days =
          DateTime.utc(today.year, today.month, today.day)
              .difference(
                DateTime.utc(
                  period.start.year,
                  period.start.month,
                  period.start.day,
                ),
              )
              .inDays +
          1;
      end = _addDays(previous.start, days);
    case StatsPeriodKind.year:
      final sameDay = DateTime(previous.start.year, today.month, today.day + 1);
      final monthEnd = DateTime(previous.start.year, today.month + 1);
      end = sameDay.isAfter(monthEnd) ? monthEnd : sameDay;
  }
  return (
    start: previous.start,
    end: end.isAfter(previous.end) ? previous.end : end,
  );
}

/// [period]'s figures next to those of [StatsPeriod.previous] (or of the
/// part of it given by [comparisonRange]).
class PeriodSummary extends Equatable {
  final StatsPeriod period;
  final PeriodTotals current;
  final PeriodTotals previous;

  /// The days [previous] covers: [[comparedStart], [comparedEnd]).
  final DateTime comparedStart;
  final DateTime comparedEnd;

  const PeriodSummary({
    required this.period,
    required this.current,
    required this.previous,
    required this.comparedStart,
    required this.comparedEnd,
  });

  double get income => current.income;
  double get spending => current.spending;
  double get net => current.net;
  double? get savingsRate => current.savingsRate;
  SpendingEntity? get largestExpense => current.largestExpense;
  SpendingEntity? get smallestExpense => current.smallestExpense;

  /// Whether the period has no income and no spending.
  bool get isEmpty => current.isEmpty;

  /// Whether [previous] covers only part of the previous period, because
  /// [period] is still running.
  bool get isPartialComparison => comparedEnd != period.previous.end;

  /// What the changes compare with: "previous month" (the whole period
  /// before), or the days it covers ("1 - 18 Sep 2026") when
  /// [isPartialComparison].
  String get comparedLabel =>
      isPartialComparison
          ? dayRangeLabel(comparedStart, _addDays(comparedEnd, -1))
          : 'previous ${period.kind.name}';

  /// Percent changes against [previous] ([percentChange]); `null` when the
  /// previous figure is 0 (or there was no expense).
  double? get incomeChange => percentChange(current.income, previous.income);
  double? get spendingChange =>
      percentChange(current.spending, previous.spending);
  double? get largestExpenseChange =>
      _expenseChange(current.largestExpense, previous.largestExpense);
  double? get smallestExpenseChange =>
      _expenseChange(current.smallestExpense, previous.smallestExpense);

  /// Net change as an amount (`-14,914 -> 41,370` is `56,284`), since a
  /// percent of a negative or sign-flipping net reads wrong. `null` when
  /// [previous] has no income and no spending.
  double? get netDifference =>
      previous.isEmpty ? null : _cents(current.net - previous.net);

  /// Savings-rate change in percentage points (`20 % -> 25 %` is `5.0`);
  /// `null` when either period has no income.
  double? get savingsRateChange {
    final now = current.savingsRate;
    final before = previous.savingsRate;
    if (now == null || before == null) return null;
    return now - before;
  }

  static double? _expenseChange(SpendingEntity? now, SpendingEntity? before) {
    if (now == null || before == null) return null;
    return percentChange(now.amount, before.amount);
  }

  @override
  List<Object?> get props => [
    period,
    current,
    previous,
    comparedStart,
    comparedEnd,
  ];
}

/// Income, spending, net, savings rate and the largest and smallest expense
/// for [period] and for the period before it. Pass [now] so that a period
/// still running is compared with the same stretch of the one before
/// ([comparisonRange]) instead of all of it.
PeriodSummary summarize(
  List<IncomeEntity> incomes,
  List<SpendingEntity> spendings,
  StatsPeriod period, {
  DateTime? now,
}) {
  final compared = comparisonRange(period, now);
  return PeriodSummary(
    period: period,
    current: _totalsFor(incomes, spendings, period.start, period.end),
    previous: _totalsFor(incomes, spendings, compared.start, compared.end),
    comparedStart: compared.start,
    comparedEnd: compared.end,
  );
}
