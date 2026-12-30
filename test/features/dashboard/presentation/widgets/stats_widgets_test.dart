import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/expense_chart.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/incomes_chart.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/monthly_rate_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/spending_breakdown_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

import '../../../../helpers/pump_app.dart';

/// What a screen reader gets for the only [ChangeText] on screen.
String spokenChange(WidgetTester tester) =>
    tester
        .widget<Semantics>(
          find
              .descendant(
                of: find.byType(ChangeText),
                matching: find.byType(Semantics),
              )
              .first,
        )
        .properties
        .label!;

void main() {
  /// Pumps [child] in a scrolling column on a phone-sized surface, so any
  /// overflow at the test font's width fails the test.
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double width = 393,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpApp(
      Builder(
        builder:
            (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: CupertinoPageScaffold(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: child,
                ),
              ),
            ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(ValueKey(key))).data!;

  final year = StatsPeriod.containing(StatsPeriodKind.year, DateTime(2026, 5));

  group('ExpenseChart', () {
    final spendings = [
      for (var m = 1; m <= 12; m++)
        SpendingEntity(
          id: 's-$m',
          category: SpendingCategory.food,
          description: 'x',
          amount: m == 7 ? 9000 : m * 100.0,
          date: DateTime(2026, m, 10),
        ),
    ];

    testWidgets('draws one bar per bucket and the tallest is the maximum', (
      tester,
    ) async {
      final buckets = spendingBuckets(spendings, year);
      await pump(
        tester,
        ExpenseChart(buckets: buckets, currency: 'PKR', title: 'Spent'),
        // Twelve month labels on a narrow phone still fit their slots.
        width: 320,
      );
      final data =
          tester
              .widget<BarChart>(find.byKey(const ValueKey('expense-chart')))
              .data;
      expect(data.barGroups, hasLength(12));
      final heights = [for (final g in data.barGroups) g.barRods.single.toY];
      final tallest = heights.indexOf(heights.reduce((a, b) => a > b ? a : b));
      expect(tallest, 6);
      expect(heights[6], 9000);
      expect(data.maxY, greaterThanOrEqualTo(9000));
      expect(textOf(tester, 'chart-label-0'), 'Jan');
      expect(textOf(tester, 'chart-label-11'), 'Dec');
      expect(textOf(tester, 'expense-chart-total'), 'Rs. 16,100');
    });

    testWidgets('an all-empty period draws flat bars on a non-zero axis', (
      tester,
    ) async {
      final buckets = spendingBuckets(const [], year);
      await pump(
        tester,
        ExpenseChart(buckets: buckets, currency: 'USD', title: 'Spent'),
      );
      final data =
          tester
              .widget<BarChart>(find.byKey(const ValueKey('expense-chart')))
              .data;
      expect(data.barGroups.every((g) => g.barRods.single.toY == 0), isTrue);
      expect(data.maxY, 1);
      expect(textOf(tester, 'expense-chart-total'), r'$0');
    });

    testWidgets('the highlighted bar has the lights, the others are pale', (
      tester,
    ) async {
      final week = StatsPeriod.containing(
        StatsPeriodKind.week,
        DateTime(2026, 10, 18),
      );
      final buckets = spendingBuckets(const [], week);
      await pump(
        tester,
        ExpenseChart(
          buckets: buckets,
          currency: 'PKR',
          title: 'This week',
          highlightIndex: 6,
        ),
      );
      final rods = [
        for (final g
            in tester
                .widget<BarChart>(find.byKey(const ValueKey('expense-chart')))
                .data
                .barGroups)
          g.barRods.single,
      ];
      expect(rods.last.gradient?.colors, [
        AppColors.chartLilac,
        AppColors.indigo,
      ]);
      expect(rods.first.gradient, isNull);
      expect(rods.first.color, AppColors.barIdle);
    });

    testWidgets('has no period picker of its own', (tester) async {
      await pump(
        tester,
        ExpenseChart(
          buckets: spendingBuckets(const [], year),
          currency: 'PKR',
          title: 'Spent',
        ),
      );
      expect(find.byKey(const ValueKey('expense-chart-kind')), findsNothing);
      expect(find.text('Year'), findsNothing);
    });

    testWidgets('empty slots answer touches too, and an empty chart says so', (
      tester,
    ) async {
      await pump(
        tester,
        ExpenseChart(
          buckets: spendingBuckets(const [], year),
          currency: 'PKR',
          title: 'Spent',
          emptyCaption: 'No spending in 2026',
        ),
      );
      final touch =
          tester
              .widget<BarChart>(find.byKey(const ValueKey('expense-chart')))
              .data
              .barTouchData;
      // fl_chart only hit-tests the rod itself unless the track counts.
      expect(touch.allowTouchBarBackDraw, isTrue);
      expect(touch.touchExtraThreshold.left, greaterThan(0));
      expect(textOf(tester, 'expense-chart-empty'), 'No spending in 2026');
    });

    testWidgets('a chart with spending has no empty caption', (tester) async {
      await pump(
        tester,
        ExpenseChart(
          buckets: spendingBuckets(spendings, year),
          currency: 'PKR',
          title: 'Spent',
          emptyCaption: 'No spending in 2026',
        ),
      );
      expect(find.byKey(const ValueKey('expense-chart-empty')), findsNothing);
    });
  });

  group('IncomesChart', () {
    final month = StatsPeriod.containing(
      StatsPeriodKind.month,
      DateTime(2026, 10, 5),
    );

    testWidgets('fills each bar to its share', (tester) async {
      final shares = incomeBySource([
        IncomeEntity(
          id: 'a',
          type: IncomeType.salary,
          amount: 500,
          date: DateTime(2026, 10, 1),
        ),
        IncomeEntity(
          id: 'b',
          type: IncomeType.business,
          amount: 500,
          date: DateTime(2026, 10, 2),
        ),
      ], month);
      await pump(tester, IncomesChart(shares: shares, currency: 'PKR'));
      final bar = tester.widget<FractionallySizedBox>(
        find.byKey(const ValueKey('income-source-bar-salary')),
      );
      expect(bar.widthFactor, 0.5);
      expect(textOf(tester, 'income-source-percent-salary'), '50%');
      final size = tester.getSize(
        find.byKey(const ValueKey('income-source-bar-salary')),
      );
      expect(size.width, greaterThan(0));
      expect(find.byKey(const ValueKey('incomes-more')), findsNothing);
    });

    testWidgets('shows the top 3 sources and "+N more"', (tester) async {
      final shares = incomeBySource([
        for (final (i, type) in IncomeType.values.indexed)
          IncomeEntity(
            id: 'i-$i',
            type: type,
            amount: 1000.0 - i * 100,
            date: DateTime(2026, 10, 3),
          ),
      ], month);
      await pump(tester, IncomesChart(shares: shares, currency: 'PKR'));
      expect(find.byType(SourceShareRow), findsNWidgets(3));
      // The rest's amount and share, so the rows add up to the total:
      // 700 + 600 of 4,000.
      expect(textOf(tester, 'incomes-more'), '+2 more, Rs. 1,300 (32.5%)');
      expect(textOf(tester, 'incomes-total'), 'Rs. 4,000');
    });

    testWidgets('every share bar has the same track, whatever its percent', (
      tester,
    ) async {
      final shares = incomeBySource([
        IncomeEntity(
          id: 'a',
          type: IncomeType.salary,
          amount: 9850,
          date: DateTime(2026, 10, 1),
        ),
        IncomeEntity(
          id: 'b',
          type: IncomeType.business,
          amount: 150,
          date: DateTime(2026, 10, 2),
        ),
      ], month);
      await pump(tester, IncomesChart(shares: shares, currency: 'PKR'));
      expect(textOf(tester, 'income-source-percent-salary'), '98.5%');
      expect(textOf(tester, 'income-source-percent-business'), '1.5%');
      double track(String name) =>
          tester
              .getSize(
                find
                    .ancestor(
                      of: find.byKey(ValueKey('income-source-bar-$name')),
                      matching: find.byType(ClipRRect),
                    )
                    .first,
              )
              .width;
      expect(track('salary'), track('business'));
    });

    testWidgets('an empty period says so', (tester) async {
      await pump(
        tester,
        const IncomesChart(
          shares: [],
          currency: 'PKR',
          emptyMessage: 'No income in October 2026',
        ),
      );
      expect(textOf(tester, 'incomes-empty'), 'No income in October 2026');
      expect(textOf(tester, 'incomes-total'), 'Rs. 0');
    });
  });

  group('SpendingBreakdownCard', () {
    final month = StatsPeriod.containing(
      StatsPeriodKind.month,
      DateTime(2026, 10, 5),
    );

    testWidgets('equal thirds still add up to 100%', (tester) async {
      final shares = spendingByCategory([
        for (final (i, c)
            in [
              SpendingCategory.food,
              SpendingCategory.shopping,
              SpendingCategory.entertainment,
            ].indexed)
          SpendingEntity(
            id: 's-$i',
            category: c,
            description: 'x',
            amount: 100,
            date: DateTime(2026, 10, 3),
          ),
      ], month);
      await pump(
        tester,
        SpendingBreakdownCard(shares: shares, currency: 'PKR'),
      );
      final texts = [
        textOf(tester, 'category-percent-food'),
        textOf(tester, 'category-percent-entertainment'),
        textOf(tester, 'category-percent-shopping'),
      ];
      expect(texts..sort(), ['33.3%', '33.3%', '33.4%']);
      final donut = tester.widget<PieChart>(
        find.byKey(const ValueKey('spending-donut')),
      );
      expect(donut.data.sections, hasLength(3));
      expect(textOf(tester, 'breakdown-total'), '300');
    });

    testWidgets('legend names get all the room the amounts leave', (
      tester,
    ) async {
      final shares = spendingByCategory([
        for (final (i, c)
            in [
              SpendingCategory.entertainment,
              SpendingCategory.transportation,
              SpendingCategory.food,
            ].indexed)
          SpendingEntity(
            id: 's-$i',
            category: c,
            description: 'x',
            amount: 6.0 - i * 2,
            date: DateTime(2026, 10, 3),
          ),
      ], month);
      await pump(
        tester,
        SpendingBreakdownCard(shares: shares, currency: 'PKR'),
        // Wide enough for "Entertainment" beside the donut (at the test
        // font's width), but not if the amount shared its line.
        width: 560,
      );
      final name = tester.renderObject<RenderParagraph>(
        find.text('Entertainment'),
      );
      expect(name.didExceedMaxLines, isFalse);
      // The amounts line up under the names, the percents on the right.
      double leftOf(String key) =>
          tester.getRect(find.byKey(ValueKey(key))).left;
      double rightOf(String key) =>
          tester.getRect(find.byKey(ValueKey(key))).right;
      final nameLeft = tester.getRect(find.text('Entertainment')).left;
      final percentRight = rightOf('category-percent-entertainment');
      for (final c in ['entertainment', 'transportation', 'food']) {
        expect(
          leftOf('category-amount-$c'),
          moreOrLessEquals(nameLeft, epsilon: 0.5),
        );
        expect(
          rightOf('category-percent-$c'),
          moreOrLessEquals(percentRight, epsilon: 0.5),
        );
      }
    });

    testWidgets('every category and source has its own chart colour', (
      tester,
    ) async {
      expect({
        for (final c in SpendingCategory.values) c.tint.chart,
      }, hasLength(SpendingCategory.values.length));
      expect({
        for (final t in IncomeType.values) t.tint.chart,
      }, hasLength(IncomeType.values.length));
      final shares = spendingByCategory([
        for (final c in SpendingCategory.values)
          SpendingEntity(
            id: c.name,
            category: c,
            description: 'x',
            amount: 100,
            date: DateTime(2026, 10, 3),
          ),
      ], month);
      await pump(
        tester,
        SpendingBreakdownCard(shares: shares, currency: 'PKR'),
      );
      final donut = tester.widget<PieChart>(
        find.byKey(const ValueKey('spending-donut')),
      );
      expect(
        [for (final section in donut.data.sections) section.color],
        [for (final share in shares) share.category.tint.chart],
      );
    });

    testWidgets('an empty period shows no donut', (tester) async {
      await pump(
        tester,
        const SpendingBreakdownCard(shares: [], currency: 'PKR'),
      );
      expect(find.byKey(const ValueKey('breakdown-empty')), findsOneWidget);
      expect(find.byType(PieChart), findsNothing);
    });
  });

  group('MonthlyRateCard', () {
    const previousMonth = Comparison(label: 'previous month');

    Text changeText(WidgetTester tester) => tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('rate-change')),
        matching: find.byType(Text),
      ),
    );

    testWidgets('a rise in an expense reads red, with the previous value', (
      tester,
    ) async {
      await pump(
        tester,
        const MonthlyRateCard(
          title: 'Highest expense',
          icon: AppAssets.arrowUp,
          value: 'Rs. 600',
          previous: 'Rs. 500',
          change: 20,
          higherIsBetter: false,
          against: previousMonth,
          what: 'expenses',
        ),
      );
      expect(textOf(tester, 'rate-previous'), 'Previous month: Rs. 500');
      final change = changeText(tester);
      expect(change.data, '20%');
      expect(spokenChange(tester), 'Up 20% vs previous month');
      expect(change.style?.color, AppColors.danger);
      expect(find.textContaining('expended'), findsNothing);
      // Expense amounts are plain ink; green is kept for good changes.
      final value = tester.widget<Text>(
        find.byKey(const ValueKey('rate-value')),
      );
      expect(value.style?.color, AppColors.ink);
    });

    testWidgets('a neutral change has no good/bad colour', (tester) async {
      await pump(
        tester,
        const MonthlyRateCard(
          title: 'Lowest expense',
          icon: AppAssets.arrowDown,
          value: 'Rs. 337',
          previous: 'Rs. 217',
          change: 55.3,
          neutral: true,
          against: previousMonth,
          what: 'expenses',
        ),
      );
      final change = changeText(tester);
      expect(change.data, '55.3%');
      expect(spokenChange(tester), 'Up 55.3% vs previous month');
      expect(change.style?.color, AppColors.muted);
    });

    testWidgets('no previous value hides the change', (tester) async {
      await pump(
        tester,
        const MonthlyRateCard(
          title: 'Savings rate',
          icon: AppAssets.savings,
          value: '40%',
          points: true,
          against: Comparison(label: 'previous week'),
          what: 'income',
        ),
      );
      expect(textOf(tester, 'rate-previous'), 'No income in the previous week');
      expect(find.byKey(const ValueKey('rate-change')), findsNothing);
    });

    testWidgets('a previous value with nothing now shows no change row', (
      tester,
    ) async {
      await pump(
        tester,
        const MonthlyRateCard(
          title: 'Highest expense',
          icon: AppAssets.arrowUp,
          value: null,
          previous: 'Rs. 500',
          higherIsBetter: false,
          against: Comparison(label: '1 - 18 Sep 2026', isRange: true),
          what: 'expenses',
        ),
      );
      expect(textOf(tester, 'rate-previous'), '1 - 18 Sep 2026: Rs. 500');
      expect(find.byKey(const ValueKey('rate-change')), findsNothing);
      expect(find.textContaining('to compare'), findsNothing);
      // The "–" placeholder is grey, not coloured like a figure.
      final value = tester.widget<Text>(
        find.byKey(const ValueKey('rate-value')),
      );
      expect(value.data, '–');
      expect(value.style?.color, AppColors.muted);
    });
  });

  group('ChangeText', () {
    Future<Text> render(WidgetTester tester, ChangeText change) async {
      await pump(tester, change);
      return tester.widget<Text>(find.byType(Text));
    }

    testWidgets('names the days compared with while a period runs', (
      tester,
    ) async {
      final text = await render(
        tester,
        const ChangeText(
          change: -12,
          higherIsBetter: false,
          against: Comparison(label: '1 - 18 Sep 2026', isRange: true),
        ),
      );
      expect(text.data, '12%');
      expect(find.byIcon(CupertinoIcons.arrowtriangle_down_fill), findsOne);
      expect(spokenChange(tester), 'Down 12% vs 1 - 18 Sep 2026');
      expect(text.style?.color, AppColors.incomeText);
    });

    testWidgets('uses the light colours on the sky', (tester) async {
      Future<Color?> colorOf(double? change) async =>
          (await render(
            tester,
            ChangeText(
              change: change,
              against: const Comparison(label: 'previous month'),
              onSky: true,
            ),
          )).style?.color;
      expect(await colorOf(5), AppColors.auroraGreen);
      expect(await colorOf(-5), AppColors.dangerOnSky);
      expect(await colorOf(0), AppColors.haze);
      expect(await colorOf(null), AppColors.haze);
    });

    testWidgets('no change has no triangle', (tester) async {
      final text = await render(
        tester,
        const ChangeText(
          change: 0,
          against: Comparison(label: 'previous month'),
        ),
      );
      expect(text.data, '0%');
      expect(find.byType(Icon), findsNothing);
      expect(spokenChange(tester), 'No change vs previous month');
    });

    testWidgets('says what is missing when there is no change', (tester) async {
      final text = await render(
        tester,
        const ChangeText(
          change: null,
          what: 'income',
          against: Comparison(label: 'previous month'),
        ),
      );
      expect(text.data, '–');
      expect(
        spokenChange(tester),
        'No income in the previous month to compare with',
      );
    });

    testWidgets('prints an amount through format', (tester) async {
      final text = await render(
        tester,
        ChangeText(
          change: 56284,
          against: const Comparison(label: 'previous week'),
          format: (v) => formatMoney(v, currency: 'PKR'),
        ),
      );
      expect(text.data, 'Rs. 56,284');
      expect(spokenChange(tester), 'Up Rs. 56,284 vs previous week');
      expect(text.style?.color, AppColors.incomeText);
    });
  });

  group('formatting', () {
    test('formatChange', () {
      expect(formatChange(null), '–');
      expect(formatChange(0), '0%');
      expect(formatChange(12.54), '+12.5%');
      expect(formatChange(-80), '-80%');
      expect(formatChange(5, points: true), '+5 pts');
      expect(formatChange(-2.34, points: true), '-2.3 pts');
      // Past 999 the figure says nothing more.
      expect(formatChange(percentChange(1e9, 0.01)), '>+999%');
      expect(formatChange(999.9), '+999.9%');
      expect(formatChange(-1500, points: true), '<-999 pts');
    });

    test('formatPercent', () {
      expect(formatPercent(50), '50%');
      expect(formatPercent(33.33), '33.3%');
      expect(formatPercent(-12.5), '-12.5%');
    });
  });
}
