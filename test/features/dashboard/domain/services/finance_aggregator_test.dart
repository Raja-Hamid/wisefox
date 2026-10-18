import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/parse.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';

SpendingEntity spending(
  double amount,
  DateTime date, {
  SpendingCategory category = SpendingCategory.food,
  String? id,
}) => SpendingEntity(
  id: id,
  category: category,
  amount: amount,
  description: 'x',
  date: date,
);

IncomeEntity income(
  double amount,
  DateTime date, {
  IncomeType type = IncomeType.salary,
}) => IncomeEntity(type: type, amount: amount, date: date);

double sumPercents(List<CategoryShare> shares) =>
    shares.fold<double>(0, (sum, s) => sum + s.percent);

void main() {
  group('StatsPeriod', () {
    test('a week starts on Monday and ends after Sunday', () {
      // Sunday 18 Oct 2026.
      final week = StatsPeriod.containing(
        StatsPeriodKind.week,
        DateTime(2026, 10, 18, 22, 15),
      );
      expect(week.start, DateTime(2026, 10, 12));
      expect(week.start.weekday, DateTime.monday);
      expect(week.end, DateTime(2026, 10, 19));
      expect(week.label, '12 - 18 Oct 2026');

      // Monday itself opens its own week.
      final monday = StatsPeriod.containing(
        StatsPeriodKind.week,
        DateTime(2026, 10, 19),
      );
      expect(monday.start, DateTime(2026, 10, 19));
      expect(monday, week.next);
    });

    test('week labels across a month and a year', () {
      final acrossMonth = StatsPeriod.containing(
        StatsPeriodKind.week,
        DateTime(2026, 10, 1),
      );
      expect(acrossMonth.start, DateTime(2026, 9, 28));
      expect(acrossMonth.label, '28 Sep - 4 Oct 2026');

      final acrossYear = StatsPeriod.containing(
        StatsPeriodKind.week,
        DateTime(2026, 1, 1),
      );
      expect(acrossYear.start, DateTime(2025, 12, 29));
      expect(acrossYear.end, DateTime(2026, 1, 5));
      expect(acrossYear.label, '29 Dec 2025 - 4 Jan 2026');
    });

    test('month and year labels and bounds', () {
      final month = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 10, 18),
      );
      expect(month.start, DateTime(2026, 10));
      expect(month.end, DateTime(2026, 11));
      expect(month.label, 'October 2026');

      final year = StatsPeriod.containing(
        StatsPeriodKind.year,
        DateTime(2026, 10, 18),
      );
      expect(year.start, DateTime(2026));
      expect(year.end, DateTime(2027));
      expect(year.label, '2026');
    });

    test('previous and next step across month and year boundaries', () {
      final jan = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 1, 15),
      );
      expect(jan.previous.start, DateTime(2025, 12));
      expect(jan.previous.end, DateTime(2026, 1));
      expect(jan.previous.label, 'December 2025');

      final dec = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 12, 31, 23, 59),
      );
      expect(dec.next.start, DateTime(2027, 1));
      expect(dec.next.label, 'January 2027');
      expect(dec.next.previous, dec);

      final year = StatsPeriod.containing(
        StatsPeriodKind.year,
        DateTime(2026, 6),
      );
      expect(year.previous.label, '2025');
      expect(year.next.label, '2027');
      expect(year.previous.next, year);

      final week = StatsPeriod.containing(
        StatsPeriodKind.week,
        DateTime(2026, 1, 2),
      );
      expect(week.previous.start, DateTime(2025, 12, 22));
      expect(week.next.start, DateTime(2026, 1, 5));
      expect(week.next.previous, week);
    });

    test('stepping through a whole year of weeks keeps Monday midnights', () {
      // Crosses both daylight-saving changes in zones that have them.
      var week = StatsPeriod.containing(StatsPeriodKind.week, DateTime(2026));
      for (var i = 0; i < 60; i++) {
        final next = week.next;
        expect(next.start, week.end);
        expect(next.start.weekday, DateTime.monday);
        expect(next.start.hour, 0);
        week = next;
      }
    });

    test('contains is start-inclusive and end-exclusive', () {
      final month = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 10, 5),
      );
      expect(month.contains(DateTime(2026, 10)), isTrue);
      expect(month.contains(DateTime(2026, 10, 31, 23, 59, 59)), isTrue);
      expect(month.contains(DateTime(2026, 11)), isFalse);
      expect(month.contains(DateTime(2026, 9, 30, 23, 59, 59)), isFalse);
    });
  });

  group('buckets', () {
    test('a week has 7 day buckets labelled Mon to Sun', () {
      final week = StatsPeriod.containing(
        StatsPeriodKind.week,
        DateTime(2026, 10, 14),
      );
      final buckets = spendingBuckets([
        spending(10, DateTime(2026, 10, 12, 0, 0)),
        spending(5, DateTime(2026, 10, 12, 23, 59)),
        spending(7, DateTime(2026, 10, 18, 23, 59)),
        spending(99, DateTime(2026, 10, 19)), // next week
        spending(99, DateTime(2026, 10, 11, 23, 59)), // previous week
      ], week);
      expect(buckets.map((b) => b.label), [
        'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
      ]);
      expect(buckets.map((b) => b.amount), [15, 0, 0, 0, 0, 0, 7]);
      expect(buckets.first.start, DateTime(2026, 10, 12));
      expect(buckets.last.end, DateTime(2026, 10, 19));
    });

    test('a month is split into Monday weeks clipped to the month', () {
      // October 2026 starts on a Thursday.
      final october = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 10, 18),
      );
      final buckets = spendingBuckets([
        spending(1, DateTime(2026, 10, 1)),
        spending(2, DateTime(2026, 10, 4, 23)),
        spending(4, DateTime(2026, 10, 5)),
        spending(8, DateTime(2026, 10, 31, 12)),
      ], october);
      expect(buckets.map((b) => b.label), ['W1', 'W2', 'W3', 'W4', 'W5']);
      expect(buckets.map((b) => b.start.day), [1, 5, 12, 19, 26]);
      expect(buckets.first.end, DateTime(2026, 10, 5));
      expect(buckets.last.end, DateTime(2026, 11));
      expect(buckets.map((b) => b.amount), [3, 4, 0, 0, 8]);

      // March 2026 starts on a Sunday and touches six weeks.
      final march = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 3, 10),
      );
      final marchBuckets = spendingBuckets(const [], march);
      expect(marchBuckets, hasLength(6));
      expect(marchBuckets.first.start, DateTime(2026, 3, 1));
      expect(marchBuckets.first.end, DateTime(2026, 3, 2));
      expect(marchBuckets.last.start, DateTime(2026, 3, 30));
      expect(marchBuckets.last.end, DateTime(2026, 4));
      for (final b in marchBuckets.skip(1)) {
        expect(b.start.weekday, DateTime.monday);
      }
    });

    test('leap-year February ends on the 29th', () {
      final feb2028 = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2028, 2, 10),
      );
      expect(feb2028.lastDay, DateTime(2028, 2, 29));
      expect(feb2028.end, DateTime(2028, 3));
      final buckets = spendingBuckets([
        spending(29, DateTime(2028, 2, 29, 20)),
        spending(1, DateTime(2028, 3, 1)),
      ], feb2028);
      expect(buckets.last.end, DateTime(2028, 3));
      expect(buckets.last.amount, 29);
      expect(buckets.fold<double>(0, (s, b) => s + b.amount), 29);

      final feb2026 = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 2, 10),
      );
      expect(feb2026.lastDay, DateTime(2026, 2, 28));
      // 2 Feb 2026 is a Monday, so W1 is the lone Sunday 1 Feb.
      final feb2026Buckets = spendingBuckets(const [], feb2026);
      expect(feb2026Buckets.map((b) => b.start.day), [1, 2, 9, 16, 23]);
      expect(feb2026Buckets.last.end, DateTime(2026, 3));

      final week = StatsPeriod.containing(
        StatsPeriodKind.week,
        DateTime(2028, 2, 29),
      );
      expect(week.label, '28 Feb - 5 Mar 2028');
      expect(
        spendingBuckets([
          spending(5, DateTime(2028, 2, 29)),
        ], week).map((b) => b.amount),
        [0, 5, 0, 0, 0, 0, 0],
      );
    });

    test('a year has 12 month buckets, Jan to Dec', () {
      final year = StatsPeriod.containing(
        StatsPeriodKind.year,
        DateTime(2026, 5),
      );
      final buckets = incomeBuckets([
        income(100, DateTime(2026, 1, 1)),
        income(50, DateTime(2026, 1, 31, 23, 59)),
        income(30, DateTime(2026, 12, 31, 23, 59)),
        income(999, DateTime(2027, 1, 1)), // next year
        income(999, DateTime(2025, 12, 31, 23, 59)), // previous year
      ], year);
      expect(buckets.map((b) => b.label), [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ]);
      expect(buckets.first.amount, 150);
      expect(buckets.last.amount, 30);
      expect(buckets.last.end, DateTime(2027));
      expect(buckets.fold<double>(0, (s, b) => s + b.amount), 180);
    });

    test('an empty period gives zero buckets of the full shape', () {
      for (final kind in StatsPeriodKind.values) {
        final period = StatsPeriod.containing(kind, DateTime(2026, 10, 18));
        final buckets = spendingBuckets(const [], period);
        expect(buckets, isNotEmpty);
        expect(buckets.every((b) => b.amount == 0), isTrue);
        expect(buckets.first.start, period.start);
        expect(buckets.last.end, period.end);
        for (var i = 1; i < buckets.length; i++) {
          expect(buckets[i].start, buckets[i - 1].end);
        }
      }
    });
  });

  group('entries near midnight UTC', () {
    // The suite must also pass under TZ=Asia/Karachi (UTC+5) and
    // TZ=America/Los_Angeles (UTC-7 in October).
    test('land on their local calendar day', () {
      final lateUtc = parseRequiredDate('2026-10-13T23:30:00Z');
      final earlyUtc = parseRequiredDate('2026-10-14T00:30:00Z');
      final offset = lateUtc.timeZoneOffset;

      // Expected local days, worked out from the zone the test runs in.
      final lateDay = DateTime(lateUtc.year, lateUtc.month, lateUtc.day);
      final earlyDay = DateTime(earlyUtc.year, earlyUtc.month, earlyUtc.day);
      if (offset >= const Duration(minutes: 30)) {
        expect(lateDay, DateTime(2026, 10, 14));
        expect(earlyDay, DateTime(2026, 10, 14));
      } else if (offset < Duration.zero) {
        expect(lateDay, DateTime(2026, 10, 13));
        expect(earlyDay, DateTime(2026, 10, 13));
      } else if (offset == Duration.zero) {
        expect(lateDay, DateTime(2026, 10, 13));
        expect(earlyDay, DateTime(2026, 10, 14));
      }

      final week = StatsPeriod.containing(StatsPeriodKind.week, lateUtc);
      final buckets = spendingBuckets([
        spending(1, lateUtc),
        spending(10, earlyUtc),
      ], week);
      for (final b in buckets) {
        final expected =
            (b.start == lateDay ? 1 : 0) + (b.start == earlyDay ? 10 : 0);
        expect(b.amount, expected, reason: '${b.label} ${b.start}');
      }
    });

    test('a UTC instant at a month edge goes to its local month', () {
      // 31 Oct 2026 21:00 UTC is 1 Nov in Karachi and 31 Oct in Los Angeles.
      final date = parseRequiredDate('2026-10-31T21:00:00Z');
      final october = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 10, 15),
      );
      final inOctober = date.month == 10;
      expect(october.contains(date), inOctober);
      expect(october.next.contains(date), !inOctober);
      if (date.timeZoneOffset >= const Duration(hours: 3)) {
        expect(inOctober, isFalse);
      } else {
        expect(inOctober, isTrue);
      }

      final yearBuckets = spendingBuckets([
        spending(5, date),
      ], StatsPeriod.containing(StatsPeriodKind.year, DateTime(2026)));
      expect(yearBuckets[inOctober ? 9 : 10].amount, 5);
    });

    test('a date-only string is local midnight of that day', () {
      final day = parseRequiredDate('2026-10-12');
      final week = StatsPeriod.containing(StatsPeriodKind.week, day);
      expect(week.start, DateTime(2026, 10, 12));
      expect(spendingBuckets([spending(2, day)], week).first.amount, 2);
    });
  });

  group('category shares', () {
    final october = StatsPeriod.containing(
      StatsPeriodKind.month,
      DateTime(2026, 10, 1),
    );

    test('an empty period has no shares', () {
      expect(spendingByCategory(const [], october), isEmpty);
      expect(
        incomeBySource([income(100, DateTime(2026, 9, 30))], october),
        isEmpty,
      );
    });

    test('a single entry is 100 %', () {
      final shares = spendingByCategory([
        spending(
          42,
          DateTime(2026, 10, 3),
          category: SpendingCategory.shopping,
        ),
      ], october);
      expect(shares, [
        const CategoryShare(
          category: SpendingCategory.shopping,
          amount: 42,
          percent: 100,
        ),
      ]);
    });

    test('sorted by amount, percents adding up to exactly 100', () {
      // Thirds: 33.3 + 33.3 + 33.3 must round one share up.
      final thirds = spendingByCategory([
        spending(1, DateTime(2026, 10, 2), category: SpendingCategory.food),
        spending(1, DateTime(2026, 10, 2), category: SpendingCategory.other),
        spending(
          1,
          DateTime(2026, 10, 2),
          category: SpendingCategory.transportation,
        ),
      ], october);
      expect(thirds.map((s) => s.percent), [33.4, 33.3, 33.3]);
      expect(sumPercents(thirds), closeTo(100, 1e-9));
      // Ties keep the enum order.
      expect(thirds.map((s) => s.category), [
        SpendingCategory.food,
        SpendingCategory.transportation,
        SpendingCategory.other,
      ]);

      final mixed = spendingByCategory([
        spending(70, DateTime(2026, 10, 2), category: SpendingCategory.food),
        spending(5, DateTime(2026, 10, 3), category: SpendingCategory.food),
        spending(
          123.45,
          DateTime(2026, 10, 4),
          category: SpendingCategory.shopping,
        ),
        spending(
          0.01,
          DateTime(2026, 10, 5),
          category: SpendingCategory.entertainment,
        ),
        spending(9, DateTime(2026, 10, 6), category: SpendingCategory.other),
        spending(500, DateTime(2026, 11, 1), category: SpendingCategory.other),
      ], october);
      expect(mixed.map((s) => s.category), [
        SpendingCategory.shopping,
        SpendingCategory.food,
        SpendingCategory.other,
        SpendingCategory.entertainment,
      ]);
      expect(mixed[1].amount, 75);
      expect(mixed[2].amount, 9);
      expect(sumPercents(mixed), closeTo(100, 1e-9));
      for (final s in mixed) {
        expect((s.percent * 10).round() / 10, closeTo(s.percent, 1e-9));
      }
    });

    test('percents add up to 100 for many random splits', () {
      var seed = 7;
      double nextAmount() {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        return (seed % 100000) / 100 + 0.01;
      }

      for (var round = 0; round < 200; round++) {
        final incomes = [
          for (final type in IncomeType.values)
            if (seed.isEven || type != IncomeType.other)
              income(nextAmount(), DateTime(2026, 10, 10), type: type),
        ];
        final shares = incomeBySource(incomes, october);
        expect(sumPercents(shares), closeTo(100, 1e-9));
        for (var i = 1; i < shares.length; i++) {
          expect(shares[i].amount, lessThanOrEqualTo(shares[i - 1].amount));
        }
      }
    });
  });

  group('summarize', () {
    final october = StatsPeriod.containing(
      StatsPeriodKind.month,
      DateTime(2026, 10, 18),
    );

    test('an empty period', () {
      final summary = summarize(const [], const [], october);
      expect(summary.isEmpty, isTrue);
      expect(summary.income, 0);
      expect(summary.spending, 0);
      expect(summary.net, 0);
      expect(summary.savingsRate, isNull);
      expect(summary.largestExpense, isNull);
      expect(summary.smallestExpense, isNull);
      expect(summary.incomeChange, isNull);
      expect(summary.spendingChange, isNull);
      expect(summary.savingsRateChange, isNull);
      expect(summary.largestExpenseChange, isNull);
      expect(summary.netDifference, isNull);
    });

    test('a single expense is both the largest and the smallest', () {
      final only = spending(12.5, DateTime(2026, 10, 4), id: 'a');
      final summary = summarize(const [], [only], october);
      expect(summary.isEmpty, isFalse);
      expect(summary.spending, 12.5);
      expect(summary.net, -12.5);
      expect(summary.largestExpense, only);
      expect(summary.smallestExpense, only);
    });

    test('savings rate is null with zero income, even with spending', () {
      final summary = summarize(const [], [
        spending(100, DateTime(2026, 10, 4)),
      ], october);
      expect(summary.income, 0);
      expect(summary.savingsRate, isNull);
    });

    test('figures, the previous period and the changes', () {
      final summary = summarize(
        [
          income(1000, DateTime(2026, 10, 1)),
          income(500, DateTime(2026, 10, 20)),
          income(1000, DateTime(2026, 9, 15)), // previous month
          income(9999, DateTime(2026, 11, 1)), // next month
        ],
        [
          spending(300, DateTime(2026, 10, 2), id: 'big-old'),
          spending(300, DateTime(2026, 10, 9), id: 'big-new'),
          spending(50, DateTime(2026, 10, 3), id: 'small'),
          spending(250, DateTime(2026, 9, 3), id: 'prev'),
        ],
        october,
      );
      expect(summary.period, october);
      expect(summary.income, 1500);
      expect(summary.spending, 650);
      expect(summary.net, 850);
      expect(summary.savingsRate, closeTo(850 / 1500 * 100, 1e-9));
      // Ties go to the newer entry.
      expect(summary.largestExpense?.id, 'big-new');
      expect(summary.smallestExpense?.id, 'small');

      expect(summary.previous.income, 1000);
      expect(summary.previous.spending, 250);
      expect(summary.previous.net, 750);
      expect(summary.previous.savingsRate, 75);
      expect(summary.previous.largestExpense?.id, 'prev');

      expect(summary.incomeChange, closeTo(50, 1e-9));
      expect(summary.spendingChange, closeTo(160, 1e-9));
      expect(summary.netDifference, 100);
      expect(summary.savingsRateChange, closeTo(850 / 1500 * 100 - 75, 1e-9));
      expect(summary.largestExpenseChange, closeTo(20, 1e-9));
      expect(summary.smallestExpenseChange, closeTo(-80, 1e-9));
    });

    test('the previous period of January is December of the year before', () {
      final january = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 1, 10),
      );
      final summary = summarize(
        [
          income(200, DateTime(2026, 1, 5)),
          income(100, DateTime(2025, 12, 31, 23)),
        ],
        const [],
        january,
      );
      expect(summary.previous.income, 100);
      expect(summary.incomeChange, closeTo(100, 1e-9));
      expect(summary.savingsRate, 100);
    });
  });

  group('summarize while the period is still running', () {
    // 100 a day all of September and 1 - 3 October.
    final daily = [
      for (var d = 1; d <= 30; d++) spending(100, DateTime(2026, 9, d, 12)),
      for (var d = 1; d <= 3; d++) spending(100, DateTime(2026, 10, d, 12)),
    ];
    final october = StatsPeriod.containing(
      StatsPeriodKind.month,
      DateTime(2026, 10, 3),
    );

    test('compares with the same days of the previous month', () {
      final summary = summarize(
        const [],
        daily,
        october,
        now: DateTime(2026, 10, 3, 9),
      );
      expect(summary.comparedStart, DateTime(2026, 9));
      expect(summary.comparedEnd, DateTime(2026, 9, 4));
      expect(summary.previous.spending, 300);
      expect(summary.spendingChange, 0);
      expect(summary.isPartialComparison, isTrue);
      expect(summary.comparedLabel, '1 - 3 Sep 2026');
    });

    test('without now (or for a past period) it takes all of the previous', () {
      final whole = summarize(const [], daily, october);
      expect(whole.previous.spending, 3000);
      expect(whole.spendingChange, closeTo(-90, 1e-9));
      expect(whole.isPartialComparison, isFalse);
      expect(whole.comparedLabel, 'previous month');

      final past = summarize(
        const [],
        daily,
        october,
        now: DateTime(2026, 11, 5),
      );
      expect(past.previous.spending, 3000);
      expect(past.isPartialComparison, isFalse);
    });

    test('a month longer than the previous one clamps to its end', () {
      final march = StatsPeriod.containing(
        StatsPeriodKind.month,
        DateTime(2026, 3, 31),
      );
      final range = comparisonRange(march, DateTime(2026, 3, 31, 20));
      expect(range.start, DateTime(2026, 2));
      expect(range.end, DateTime(2026, 3));
      final summary = summarize(
        const [],
        const [],
        march,
        now: DateTime(2026, 3, 31, 20),
      );
      expect(summary.isPartialComparison, isFalse);
      expect(summary.comparedLabel, 'previous month');

      // 30 March: all 28 days of February.
      expect(
        comparisonRange(march, DateTime(2026, 3, 30)).end,
        DateTime(2026, 3),
      );
      // 10 March: 1 - 10 February.
      expect(
        comparisonRange(march, DateTime(2026, 3, 10, 23, 59)).end,
        DateTime(2026, 2, 11),
      );
    });

    test('a week compares Monday to today with last Monday to that day', () {
      // Thursday 15 Oct 2026.
      final now = DateTime(2026, 10, 15, 8);
      final week = StatsPeriod.containing(StatsPeriodKind.week, now);
      final range = comparisonRange(week, now);
      expect(range.start, DateTime(2026, 10, 5));
      expect(range.end, DateTime(2026, 10, 9));
      final summary = summarize(const [], const [], week, now: now);
      expect(summary.comparedLabel, '5 - 8 Oct 2026');
    });

    test('a year compares to the same date a year before', () {
      final now = DateTime(2026, 10, 18, 12);
      final year = StatsPeriod.containing(StatsPeriodKind.year, now);
      final range = comparisonRange(year, now);
      expect(range.start, DateTime(2025));
      expect(range.end, DateTime(2025, 10, 19));
      final summary = summarize(const [], const [], year, now: now);
      expect(summary.comparedLabel, '1 Jan - 18 Oct 2025');

      // 29 Feb 2028 against 1 Jan - 28 Feb 2027, not into March.
      final leap = DateTime(2028, 2, 29, 12);
      expect(
        comparisonRange(
          StatsPeriod.containing(StatsPeriodKind.year, leap),
          leap,
        ).end,
        DateTime(2027, 3),
      );
      // 31 Dec: the whole previous year.
      final lastDay = DateTime(2026, 12, 31, 23);
      expect(
        comparisonRange(
          StatsPeriod.containing(StatsPeriodKind.year, lastDay),
          lastDay,
        ).end,
        DateTime(2026),
      );
    });

    test('the first day of a month compares with the first day only', () {
      final now = DateTime(2026, 11, 1, 0, 5);
      final november = StatsPeriod.containing(StatsPeriodKind.month, now);
      final summary = summarize(const [], daily, november, now: now);
      expect(summary.comparedEnd, DateTime(2026, 10, 2));
      expect(summary.previous.spending, 100);
      expect(summary.comparedLabel, '1 Oct 2026');
    });
  });

  group('totals are whole cents', () {
    final october = StatsPeriod.containing(
      StatsPeriodKind.month,
      DateTime(2026, 10, 18),
    );

    test('float noise never makes a zero net negative', () {
      final summary = summarize(
        [income(0.3, DateTime(2026, 10, 2))],
        [
          spending(0.1, DateTime(2026, 10, 2)),
          spending(0.2, DateTime(2026, 10, 2)),
        ],
        october,
      );
      expect(summary.net, 0);
      expect(summary.net.isNegative, isFalse);
      expect(summary.savingsRate, 0);
    });

    test('a zero previous net gives no change', () {
      final summary = summarize(
        [income(0.3, DateTime(2026, 9, 2)), income(10, DateTime(2026, 10, 2))],
        [
          spending(0.1, DateTime(2026, 9, 2)),
          spending(0.2, DateTime(2026, 9, 2)),
        ],
        october,
      );
      expect(summary.previous.net, 0);
      expect(summary.netDifference, 10);
    });
  });

  group('netDifference', () {
    final week = StatsPeriod.containing(
      StatsPeriodKind.week,
      DateTime(2026, 10, 14),
    );

    test('is an amount, also across a sign change', () {
      final summary = summarize(
        [
          income(100, DateTime(2026, 10, 6)), // previous week
          income(50000, DateTime(2026, 10, 13)),
        ],
        [
          spending(15014, DateTime(2026, 10, 7)),
          spending(8630, DateTime(2026, 10, 14)),
        ],
        week,
      );
      expect(summary.previous.net, -14914);
      expect(summary.net, 41370);
      expect(summary.netDifference, 56284);
    });

    test('is null when the previous period is empty', () {
      final summary = summarize(
        [income(100, DateTime(2026, 10, 13))],
        const [],
        week,
      );
      expect(summary.netDifference, isNull);
    });
  });

  group('dayRangeLabel', () {
    test('drops what the two days share', () {
      expect(
        dayRangeLabel(DateTime(2026, 9, 1), DateTime(2026, 9, 18)),
        '1 - 18 Sep 2026',
      );
      expect(
        dayRangeLabel(DateTime(2026, 9, 28), DateTime(2026, 10, 4)),
        '28 Sep - 4 Oct 2026',
      );
      expect(
        dayRangeLabel(DateTime(2025, 12, 29), DateTime(2026, 1, 4)),
        '29 Dec 2025 - 4 Jan 2026',
      );
      expect(
        dayRangeLabel(DateTime(2026, 10, 4), DateTime(2026, 10, 4)),
        '4 Oct 2026',
      );
    });
  });

  group('percentChange', () {
    test('is null when the previous value is 0', () {
      expect(percentChange(100, 0), isNull);
      expect(percentChange(0, 0), isNull);
    });

    test('is relative to the size of the previous value', () {
      expect(percentChange(150, 100), closeTo(50, 1e-9));
      expect(percentChange(50, 100), closeTo(-50, 1e-9));
      expect(percentChange(0, 100), closeTo(-100, 1e-9));
      expect(percentChange(-50, -100), closeTo(50, 1e-9));
      expect(percentChange(-200, -100), closeTo(-100, 1e-9));
    });
  });
}
