import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/glass.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/expense_chart.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/incomes_chart.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/monthly_rate_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/spending_breakdown_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/statistics_period_scope.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

typedef _StatsData =
    ({
      bool hasData,
      bool failed,
      String? loadError,
      List<IncomeEntity> incomes,
      List<SpendingEntity> spendings,
      String currency,
    });

/// The Statistics tab. On the sky: a Week/Month/Year picker, a
/// "‹ October 2026 ›" stepper (from the oldest entry's period to today's,
/// with "Back to this month" once stepped away) and the period's income,
/// spending and net. Below: the spending chart, spending by category, income
/// sources and rates. Figures are compared with the period before (only its
/// first N days while the period is still running, see `comparisonRange`).
/// Everything is computed from the dashboard's lists by
/// `finance_aggregator.dart`; nothing is fetched here.
class StatisticsScreen extends StatefulWidget {
  /// Source of "now" (the starting period and the stepper's limit).
  /// Defaults to [DateTime.now]; tests pass a fixed clock.
  final DateTime Function()? clock;

  const StatisticsScreen({super.key, this.clock});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  StatsPeriodKind _kind = StatsPeriodKind.month;

  /// A past period the user stepped to. `null` follows the period holding
  /// "now", so an open tab moves on to the new day, week or month by itself
  /// (the [MinuteTicker] rebuilds it).
  StatsPeriod? _pinned;

  StatisticsPeriodRequest? _request;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  StatsPeriod _periodAt(DateTime now) =>
      _pinned ?? StatsPeriod.containing(_kind, now);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final request = StatisticsPeriodScope.maybeOf(context);
    if (request == _request) return;
    _request?.removeListener(_onRequest);
    _request = request?..addListener(_onRequest);
    // A request made before this tab was first built.
    final kind = request?.take();
    if (kind != null) {
      _kind = kind;
      _pinned = null;
    }
  }

  @override
  void dispose() {
    _request?.removeListener(_onRequest);
    super.dispose();
  }

  void _onRequest() {
    final kind = _request?.take();
    if (kind == null || !mounted) return;
    setState(() {
      _kind = kind;
      _pinned = null;
    });
  }

  void _show(StatsPeriod period) {
    setState(() {
      _kind = period.kind;
      _pinned = period.contains(_now()) ? null : period;
    });
  }

  void _setKind(StatsPeriodKind kind) {
    if (kind == _kind) return;
    // Stay near what is on screen: the current period keeps "now", a past
    // one keeps its first day (October 2025 -> the year 2025).
    final now = _now();
    final shown = _periodAt(now);
    final anchor = shown.contains(now) ? now : shown.start;
    _show(StatsPeriod.containing(kind, anchor));
  }

  void _step(int direction) {
    final shown = _periodAt(_now());
    _show(direction < 0 ? shown.previous : shown.next);
  }

  void _showCurrent() => setState(() => _pinned = null);

  /// The oldest entry's date, or `null` with no entries. The stepper stops
  /// at the period holding it.
  static DateTime? _earliestOf(_StatsData data) {
    DateTime? earliest;
    for (final date in [
      for (final i in data.incomes) i.date,
      for (final s in data.spendings) s.date,
    ]) {
      if (earliest == null || date.isBefore(earliest)) earliest = date;
    }
    return earliest;
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<DashboardBloc, DashboardState, _StatsData>(
      selector:
          (state) => (
            hasData: state.hasData,
            failed: state.status == DashboardStatus.failure,
            loadError: state.loadError,
            incomes: state.incomes,
            spendings: state.spendings,
            currency: _currencyOf(state),
          ),
      // The ticker moves a followed period on at midnight and on resume.
      builder:
          (context, data) => MinuteTicker(
            builder:
                (context) =>
                    data.hasData
                        ? _ready(context, data)
                        : AuroraPage(
                          scrollKey: const ValueKey('stats-scroll'),
                          onRefresh: () => _refresh(context),
                          titleBar: const AuroraTabTitle('Statistics'),
                          // About as tall as the loaded sky, so the snow
                          // hardly moves when the data arrives.
                          header: SizedBox(height: 200.h),
                          slivers: [
                            AuroraFill(
                              child: Center(
                                child:
                                    data.failed
                                        ? ErrorRetry(
                                          message:
                                              data.loadError ??
                                              "Couldn't load your statistics.",
                                          onRetry: () => _retry(context),
                                        )
                                        : const CupertinoActivityIndicator(),
                              ),
                            ),
                          ],
                        ),
          ),
    );
  }

  Widget _ready(BuildContext context, _StatsData data) {
    final now = _now();
    final period = _periodAt(now);
    final summary = summarize(data.incomes, data.spendings, period, now: now);
    final when = _phrase(period, now);
    final earliest = _earliestOf(data);
    final canGoPrevious = earliest != null && earliest.isBefore(period.start);
    // Periods after the one holding "now" have nothing in them yet.
    final canGoNext = !period.next.start.isAfter(now);
    final back =
        _pinned == null
            ? null
            : Semantics(
              key: const ValueKey('stats-current'),
              label: 'Back to this ${periodNoun(period.kind)}',
              button: true,
              excludeSemantics: true,
              onTap: _showCurrent,
              child: SkyPillButton(
                label: 'This ${periodNoun(period.kind)}',
                onPressed: _showCurrent,
              ),
            );
    return AuroraPage(
      scrollKey: const ValueKey('stats-scroll'),
      onRefresh: () => _refresh(context),
      titleBarHeight:
          kMinInteractiveDimensionCupertino +
          10 +
          SkySegmentedControl.heightOf(context),
      titleBar: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuroraTabTitle('Statistics', trailing: back),
          const SizedBox(height: 10),
          SkySegmentedControl<StatsPeriodKind>(
            segments: {
              for (final k in StatsPeriodKind.values) k: periodKindLabel(k),
            },
            selected: period.kind,
            onChanged: _setKind,
            keyOf: (k) => ValueKey('stats-period-${k.name}'),
          ),
        ],
      ),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 10.h),
          _PeriodStepper(
            label: period.label,
            onPrevious: canGoPrevious ? () => _step(-1) : null,
            onNext: canGoNext ? () => _step(1) : null,
          ),
          SizedBox(height: 8.h),
          _Figures(summary: summary, currency: data.currency),
        ],
      ),
      slivers: [
        if (data.failed)
          SliverToBoxAdapter(
            child: ErrorRetry(
              message: data.loadError ?? "Couldn't refresh your data.",
              onRetry: () => _retry(context),
            ),
          ),
        if (summary.isEmpty)
          AuroraFill(
            child: EmptyState(
              key: const ValueKey('stats-empty'),
              asset: AppAssets.chartSquare,
              title: 'Nothing $when',
              message:
                  'Incomes and spendings you add for this '
                  '${periodNoun(period.kind)} will show up here.',
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              24.w,
              4.h,
              24.w,
              MediaQuery.paddingOf(context).bottom + 24.h,
            ),
            sliver: SliverList.list(
              children: [
                SectionHeader(_chartTitle(period.kind)),
                Builder(
                  builder: (context) {
                    final buckets = _labelled(
                      spendingBuckets(data.spendings, period),
                      period,
                    );
                    final today = buckets.indexWhere((b) => b.contains(now));
                    return ExpenseChart(
                      buckets: buckets,
                      currency: data.currency,
                      title: 'spent $when',
                      highlightIndex: today < 0 ? null : today,
                      emptyCaption: 'No spending $when',
                    );
                  },
                ),
                SizedBox(height: 24.h),
                const SectionHeader('By category'),
                SizedBox(height: 4.h),
                SpendingBreakdownCard(
                  shares: spendingByCategory(data.spendings, period),
                  currency: data.currency,
                  emptyMessage: 'No spending $when',
                ),
                SizedBox(height: 24.h),
                const SectionHeader('Income sources'),
                IncomesChart(
                  shares: incomeBySource(data.incomes, period),
                  currency: data.currency,
                  title: 'earned $when',
                  emptyMessage: 'No income $when',
                ),
                SizedBox(height: 24.h),
                const SectionHeader('Rates'),
                ..._rates(summary, data.currency, when),
              ],
            ),
          ),
      ],
    );
  }

  /// "in October 2026", "in 2026", or "this week" / "that week" for a week,
  /// whose dates are in the stepper already.
  static String _phrase(StatsPeriod period, DateTime now) =>
      period.kind == StatsPeriodKind.week
          ? (period.contains(now) ? 'this week' : 'that week')
          : 'in ${period.label}';

  static String _chartTitle(StatsPeriodKind kind) => switch (kind) {
    StatsPeriodKind.week => 'Spending by day',
    StatsPeriodKind.month => 'Spending by week',
    StatsPeriodKind.year => 'Spending by month',
  };

  /// A month's weeks labelled with their days ("7-13") instead of "W2".
  static List<ChartBucket> _labelled(
    List<ChartBucket> buckets,
    StatsPeriod period,
  ) {
    if (period.kind != StatsPeriodKind.month) return buckets;
    String days(ChartBucket b) {
      final first = b.start.day;
      final last = DateTime(b.end.year, b.end.month, b.end.day - 1).day;
      return first == last ? '$first' : '$first-$last';
    }

    return [
      for (final b in buckets)
        ChartBucket(
          label: days(b),
          start: b.start,
          end: b.end,
          amount: b.amount,
        ),
    ];
  }

  List<Widget> _rates(PeriodSummary summary, String currency, String when) {
    String money(double v) => formatMoney(v, currency: currency);
    String? detailOf(SpendingEntity? s) {
      if (s == null) return null;
      final description = s.description?.trim() ?? '';
      final what = description.isNotEmpty ? description : s.category.label;
      return '$what, ${shortDate(s.date)}';
    }

    final largest = summary.largestExpense;
    final smallest = summary.smallestExpense;
    final previousLargest = summary.previous.largestExpense;
    final previousSmallest = summary.previous.smallestExpense;
    final rate = summary.savingsRate;
    final previousRate = summary.previous.savingsRate;
    final against = Comparison.of(summary);
    return [
      MonthlyRateCard(
        key: const ValueKey('stats-rate-largest'),
        title: 'Highest expense',
        icon: AppAssets.arrowUp,
        value: largest == null ? null : money(largest.amount),
        detail: detailOf(largest),
        previous:
            previousLargest == null ? null : money(previousLargest.amount),
        change: summary.largestExpenseChange,
        higherIsBetter: false,
        against: against,
        what: 'expenses',
      ),
      // A bigger smallest expense is neither good nor bad, so its change
      // has no colour.
      MonthlyRateCard(
        key: const ValueKey('stats-rate-smallest'),
        title: 'Lowest expense',
        icon: AppAssets.arrowDown,
        value: smallest == null ? null : money(smallest.amount),
        detail: detailOf(smallest),
        previous:
            previousSmallest == null ? null : money(previousSmallest.amount),
        change: summary.smallestExpenseChange,
        neutral: true,
        against: against,
        what: 'expenses',
      ),
      MonthlyRateCard(
        key: const ValueKey('stats-rate-savings'),
        title: 'Savings rate',
        icon: AppAssets.savings,
        value: rate == null ? null : formatPercent(rate),
        valueColor:
            rate != null && rate < 0 ? AppColors.danger : AppColors.incomeText,
        tint: CategoryTint.green,
        detail:
            rate == null ? 'No income $when' : 'Of income left after spending',
        previous: previousRate == null ? null : formatPercent(previousRate),
        change: summary.savingsRateChange,
        points: true,
        against: against,
        what: 'income',
      ),
    ];
  }

  static String _currencyOf(DashboardState state) {
    final code = state.user?.currency?.trim() ?? '';
    return code.isEmpty ? 'PKR' : code;
  }

  static void _retry(BuildContext context) =>
      context.read<DashboardBloc>().add(const DashboardRefreshed());

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<DashboardBloc>();
    final done = bloc.stream.firstWhere((state) => !state.isLoading);
    bloc.add(const DashboardRefreshed());
    try {
      await done.timeout(const Duration(seconds: 30));
    } on TimeoutException {
      // Stop the spinner; the bloc still reports the result when it lands.
    } on StateError {
      // The bloc closed before the refresh finished.
    }
  }
}

/// "‹ October 2026 ›". [onNext] is null (and the arrow faded) for the
/// period holding today, [onPrevious] for the one holding the oldest entry.
class _PeriodStepper extends StatelessWidget {
  final String label;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _PeriodStepper({
    required this.label,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SkyIconButton(
          key: const ValueKey('stats-prev'),
          icon: CupertinoIcons.chevron_left,
          semanticLabel: 'Previous period',
          onPressed: onPrevious,
        ),
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                key: const ValueKey('stats-period-label'),
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        SkyIconButton(
          key: const ValueKey('stats-next'),
          icon: CupertinoIcons.chevron_right,
          semanticLabel: 'Next period',
          onPressed: onNext,
        ),
      ],
    );
  }
}

typedef _Figure =
    ({
      String label,
      String value,
      String spoken,
      String key,
      Color color,
      double? change,
      bool higherIsBetter,
      String? what,
      String Function(double)? format,
    });

/// Income, spending and net for the period, each with its change against
/// the previous period (or the same days of it while the period runs), and
/// one line under them saying what they are compared with.
///
/// The three stand side by side; when large text or long amounts leave too
/// little room for that, they go under each other.
class _Figures extends StatelessWidget {
  final PeriodSummary summary;
  final String currency;

  const _Figures({required this.summary, required this.currency});

  @override
  Widget build(BuildContext context) {
    final against = Comparison.of(summary);
    // With nothing at all to compare with, the line underneath says so once,
    // instead of a dash under every figure.
    final comparable = !summary.previous.isEmpty;
    final figures = <_Figure>[
      (
        label: 'Income',
        value: plainAmount(summary.income),
        spoken: formatMoney(summary.income, currency: currency),
        key: 'stats-income',
        color: AppColors.auroraGreen,
        change: summary.incomeChange,
        higherIsBetter: true,
        what: 'income',
        format: null,
      ),
      (
        label: 'Spending',
        value: plainAmount(summary.spending),
        spoken: formatMoney(summary.spending, currency: currency),
        key: 'stats-spending',
        color: AppColors.white,
        change: summary.spendingChange,
        higherIsBetter: false,
        what: 'spending',
        format: null,
      ),
      (
        label: 'Net',
        value: plainAmount(summary.net, signed: true),
        spoken: formatMoney(summary.net, currency: currency, signed: true),
        key: 'stats-net',
        color: summary.net < 0 ? AppColors.dangerOnSky : AppColors.white,
        // An amount, not a percent: a percent of a negative or
        // sign-flipping net reads wrong.
        change: summary.netDifference,
        higherIsBetter: true,
        what: null,
        format: plainAmount,
      ),
    ];

    Widget figure(_Figure f) => SkyFigure(
      label: f.label,
      value: f.value,
      valueSemantics: f.spoken,
      valueKey: ValueKey(f.key),
      color: f.color,
    );
    Widget change(_Figure f) => ChangeText(
      key: ValueKey('${f.key}-change'),
      change: f.change,
      against: against,
      higherIsBetter: f.higherIsBetter,
      what: f.what,
      format: f.format,
      onSky: true,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = 14.w;
            final room = constraints.maxWidth - 2 * gap;
            final widths = [for (final f in figures) _widthOf(context, f)];
            final needed = widths.fold<double>(0, (sum, w) => sum + w);
            final beside =
                MediaQuery.textScalerOf(context).scale(1) <= 1.2 &&
                needed * 0.75 <= room;
            if (!beside) {
              return Column(
                children: [
                  for (final (i, f) in figures.indexed) ...[
                    if (i > 0) SizedBox(height: 10.h),
                    MergeSemantics(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(flex: 3, child: figure(f)),
                          if (comparable) ...[
                            SizedBox(width: gap),
                            Flexible(flex: 2, child: change(f)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
            }
            // Equal columns when everything fits in them. Otherwise each gets
            // room for its own width, so all three amounts shrink alike.
            final equal = widths.every((w) => w <= room / 3);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, f) in figures.indexed) ...[
                  if (i > 0) SizedBox(width: gap),
                  Expanded(
                    flex: equal ? 1 : widths[i].ceil(),
                    child: MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          figure(f),
                          if (comparable) ...[SizedBox(height: 2.h), change(f)],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        SizedBox(height: 10.h),
        Text(
          comparable ? against.vs : 'Nothing ${against.inText} to compare with',
          key: const ValueKey('stats-compared'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.haze, fontSize: 12.sp),
        ),
      ],
    );
  }

  /// The width [figure] takes unshrunk: the widest of its label, amount and
  /// change.
  static double _widthOf(BuildContext context, _Figure figure) {
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        maxLines: 1,
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final amount = measure(
      figure.value,
      TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700),
    );
    final change =
        measure(
          ChangeText.sizeLabel(figure.change, format: figure.format),
          ChangeText.textStyle,
        ) +
        9.sp +
        4.w;
    final label = measure(figure.label, TextStyle(fontSize: 13.sp));
    // A pixel to spare, so rounding never shrinks a figure that fits.
    return math.max(label, math.max(amount, change)) + 1;
  }
}
