import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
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

/// The Statistics tab: a Week/Month/Year picker and a "‹ October 2026 ›"
/// stepper (from the oldest entry's period to today's, with "Back to this
/// month" once stepped away), then the selected period's Overview, spending
/// chart, spending by category, income sources and rates, each compared
/// with the period before (only its first N days while the period is still
/// running, see `comparisonRange`). Everything is computed from the dashboard's lists by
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
                (context) => CupertinoPageScaffold(
                  backgroundColor: AppColors.eggWhite,
                  child: SafeArea(
                    bottom: false,
                    child: CustomScrollView(
                      key: const ValueKey('stats-scroll'),
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      slivers: [
                        CupertinoSliverRefreshControl(
                          onRefresh: () => _refresh(context),
                        ),
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 0),
                          sliver: SliverToBoxAdapter(
                            child: Text(
                              'Statistics',
                              style: TextStyle(
                                color: AppColors.lightBlack,
                                fontSize: 25.sp,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        if (!data.hasData)
                          SliverFillRemaining(
                            hasScrollBody: false,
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
                          )
                        else
                          ..._content(context, data),
                      ],
                    ),
                  ),
                ),
          ),
    );
  }

  List<Widget> _content(BuildContext context, _StatsData data) {
    final now = _now();
    final period = _periodAt(now);
    final summary = summarize(data.incomes, data.spendings, period, now: now);
    final earliest = _earliestOf(data);
    final canGoPrevious = earliest != null && earliest.isBefore(period.start);
    // Periods after the one holding "now" have nothing in them yet.
    final canGoNext = !period.next.start.isAfter(now);
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 0),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data.failed)
                Padding(
                  padding: EdgeInsets.only(bottom: 10.h),
                  child: ErrorRetry(
                    message: data.loadError ?? "Couldn't refresh your data.",
                    onRetry: () => _retry(context),
                  ),
                ),
              _KindSelector(kind: period.kind, onChanged: _setKind),
              SizedBox(height: 8.h),
              _PeriodStepper(
                label: period.label,
                onPrevious: canGoPrevious ? () => _step(-1) : null,
                onNext: canGoNext ? () => _step(1) : null,
              ),
              if (_pinned != null)
                Center(
                  child: CupertinoButton(
                    key: const ValueKey('stats-current'),
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 4.h,
                    ),
                    minimumSize: const Size.square(
                      kMinInteractiveDimensionCupertino,
                    ),
                    onPressed: _showCurrent,
                    child: Text(
                      'Back to this ${periodNoun(period.kind)}',
                      style: TextStyle(
                        color: AppColors.darkBlue,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      if (summary.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            key: const ValueKey('stats-empty'),
            asset: AppAssets.chartSquare,
            title: 'Nothing in ${period.label}',
            message:
                'Incomes and spendings you add for this '
                '${periodNoun(period.kind)} will show up here.',
          ),
        )
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            20.w,
            8.h,
            20.w,
            (kToolbarHeight * 0.75).h,
          ),
          sliver: SliverList.list(
            children: [
              const _SectionTitle('Overview'),
              _OverviewCard(summary: summary, currency: data.currency),
              const _SectionTitle('Spending chart'),
              Builder(
                builder: (context) {
                  final buckets = spendingBuckets(data.spendings, period);
                  final today = buckets.indexWhere((b) => b.contains(now));
                  return ExpenseChart(
                    buckets: buckets,
                    currency: data.currency,
                    title: 'Spent in ${period.label}',
                    highlightIndex: today < 0 ? null : today,
                    emptyCaption: 'No spending in ${period.label}',
                  );
                },
              ),
              const _SectionTitle('By category'),
              SpendingBreakdownCard(
                shares: spendingByCategory(data.spendings, period),
                currency: data.currency,
                emptyMessage: 'No spending in ${period.label}',
              ),
              const _SectionTitle('Income sources'),
              IncomesChart(
                shares: incomeBySource(data.incomes, period),
                currency: data.currency,
                emptyMessage: 'No income in ${period.label}',
              ),
              const _SectionTitle('Rates'),
              ..._rates(summary, data.currency),
            ],
          ),
        ),
    ];
  }

  List<Widget> _rates(PeriodSummary summary, String currency) {
    String money(double v) => formatMoney(v, currency: currency);
    String? detailOf(SpendingEntity? s) {
      if (s == null) return null;
      final description = s.description?.trim() ?? '';
      final what = description.isNotEmpty ? description : s.category.label;
      return '$what · ${shortDate(s.date)}';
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
      SizedBox(height: 12.h),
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
      SizedBox(height: 12.h),
      MonthlyRateCard(
        key: const ValueKey('stats-rate-savings'),
        title: 'Savings rate',
        icon: AppAssets.savings,
        value: rate == null ? null : formatPercent(rate),
        valueColor:
            rate != null && rate < 0 ? statsBadColor : AppColors.lightGreen,
        detail:
            rate == null
                ? 'No income in ${summary.period.label}'
                : 'Of income left after spending',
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

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 16.h, bottom: 10.h),
      child: Text(
        title,
        style: TextStyle(
          color: AppColors.lightBlack,
          fontSize: 16.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Week / Month / Year.
class _KindSelector extends StatelessWidget {
  final StatsPeriodKind kind;
  final ValueChanged<StatsPeriodKind> onChanged;

  const _KindSelector({required this.kind, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(4.r),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.segmentDark, AppColors.segmentLight],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(15.r),
      ),
      child: CupertinoSlidingSegmentedControl<StatsPeriodKind>(
        thumbColor: AppColors.lightGreyish,
        backgroundColor: Colors.transparent,
        groupValue: kind,
        onValueChanged: (value) {
          if (value != null) onChanged(value);
        },
        children: {
          for (final k in StatsPeriodKind.values)
            k: Container(
              // The minimum tap target, also on short screens.
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimensionCupertino,
              ),
              alignment: Alignment.center,
              child: Text(
                periodKindLabel(k),
                key: ValueKey('stats-period-${k.name}'),
                style: TextStyle(
                  color: k == kind ? AppColors.darkBlue : AppColors.white,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        },
      ),
    );
  }
}

/// "‹ October 2026 ›". [onNext] is null (and the arrow greyed out) for the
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
    Widget arrow(Key key, IconData icon, String semantics, VoidCallback? on) {
      return CupertinoButton(
        key: key,
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(kMinInteractiveDimensionCupertino),
        onPressed: on,
        child: Icon(
          icon,
          size: 22.r,
          semanticLabel: semantics,
          color:
              on == null
                  ? AppColors.darkGrey.withValues(alpha: 0.4)
                  : AppColors.darkBlue,
        ),
      );
    }

    return Row(
      children: [
        arrow(
          const ValueKey('stats-prev'),
          CupertinoIcons.chevron_left,
          'Previous period',
          onPrevious,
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
                  color: AppColors.lightBlack,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        arrow(
          const ValueKey('stats-next'),
          CupertinoIcons.chevron_right,
          'Next period',
          onNext,
        ),
      ],
    );
  }
}

/// Income, spending and net for the period, each with its change against
/// the previous period (or the same days of it while the period runs).
class _OverviewCard extends StatelessWidget {
  final PeriodSummary summary;
  final String currency;

  const _OverviewCard({required this.summary, required this.currency});

  @override
  Widget build(BuildContext context) {
    final against = Comparison.of(summary);
    Widget row(
      String label,
      String value,
      String key,
      Color color,
      double? change, {
      bool higherIsBetter = true,
      String? what,
      String Function(double)? format,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.offWhite, fontSize: 12.sp),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: ValueKey(key),
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 20.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ChangeText(
            key: ValueKey('$key-change'),
            change: change,
            against: against,
            higherIsBetter: higherIsBetter,
            what: what,
            format: format,
          ),
        ],
      );
    }

    Widget divider() => Padding(
      padding: EdgeInsets.symmetric(vertical: 10.h),
      child: Container(
        height: 1,
        color: AppColors.white.withValues(alpha: 0.2),
      ),
    );

    return StatsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(
            'Income',
            formatMoney(summary.income, currency: currency),
            'stats-income',
            AppColors.lightGreen,
            summary.incomeChange,
            what: 'income',
          ),
          divider(),
          row(
            'Spending',
            formatMoney(summary.spending, currency: currency),
            'stats-spending',
            AppColors.white,
            summary.spendingChange,
            higherIsBetter: false,
            what: 'spending',
          ),
          divider(),
          row(
            'Net',
            formatMoney(summary.net, currency: currency, signed: true),
            'stats-net',
            summary.net < 0 ? statsBadColor : AppColors.white,
            // An amount, not a percent: a percent of a negative or
            // sign-flipping net reads wrong.
            summary.netDifference,
            format: (v) => formatMoney(v, currency: currency, signed: true),
          ),
        ],
      ),
    );
  }
}
