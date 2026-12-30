import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/expense_chart.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/statistics_period_scope.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transactions_segment.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/features/profile/presentation/utils/avatar_url.dart';

/// The user's currency code, defaulting to PKR.
String _currencyOf(DashboardState state) {
  final code = state.user?.currency?.trim() ?? '';
  return code.isEmpty ? 'PKR' : code;
}

/// Greeting for the hour of [now]: morning 5-11, afternoon 12-16, evening
/// 17-20, night otherwise.
String greetingFor(DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 12) return 'Good morning';
  if (h >= 12 && h < 17) return 'Good afternoon';
  if (h >= 17 && h < 21) return 'Good evening';
  return 'Good night';
}

class HomeScreen extends StatelessWidget {
  /// Source of "now" for the greeting, "This month" totals and relative
  /// times. Defaults to [DateTime.now]; tests pass a fixed clock.
  final DateTime Function()? clock;

  const HomeScreen({super.key, this.clock});

  DateTime _now() => (clock ?? DateTime.now)();

  @override
  Widget build(BuildContext context) {
    // The shell sends DashboardStarted; this screen only refreshes. Change
    // feedback (dialogs) comes from DashboardFeedbackListener in the shell,
    // so actions (which only change `state.action`) never rebuild Home.
    return BlocBuilder<DashboardBloc, DashboardState>(
      buildWhen:
          (previous, current) =>
              previous.hasData != current.hasData ||
              (previous.status == DashboardStatus.failure) !=
                  (current.status == DashboardStatus.failure) ||
              previous.loadError != current.loadError,
      builder: (context, state) {
        final failed = state.status == DashboardStatus.failure;
        return AuroraPage(
          fox: true,
          onRefresh: () => _refresh(context),
          header:
              state.hasData
                  ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(now: _now),
                      SizedBox(height: 26.h),
                      _Balance(now: _now),
                      // Room for the fox under the figures.
                      SizedBox(height: _foxBelow(context) ? 72.r : 44.r),
                    ],
                  )
                  : SizedBox(height: 250.h),
          slivers: [
            if (!state.hasData)
              AuroraFill(
                child:
                    failed
                        ? ErrorRetry(
                          message:
                              state.loadError ?? "Couldn't load your data.",
                          onRetry: () => _retry(context),
                        )
                        : const Center(child: CupertinoActivityIndicator()),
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
                    if (failed)
                      ErrorRetry(
                        message:
                            state.loadError ?? "Couldn't refresh your data.",
                        onRetry: () => _retry(context),
                      ),
                    SectionHeader(
                      'This week',
                      actionLabel: 'See all',
                      actionKey: const ValueKey('home-chart-see-all'),
                      onAction:
                          () => showStatistics(context, StatsPeriodKind.week),
                    ),
                    _WeekChart(now: _now),
                    SizedBox(height: 18.h),
                    SectionHeader(
                      'Recent spendings',
                      actionLabel: 'See all',
                      actionKey: const ValueKey('home-spendings-see-all'),
                      onAction:
                          () => showTransactions(
                            context,
                            TransactionKind.spending,
                          ),
                    ),
                    _RecentSpendings(now: _now),
                  ],
                ),
              ),
          ],
        );
      },
    );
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

/// Time-of-day greeting, name and avatar. Tapping it opens Profile inside
/// the Home tab's navigator.
class _Header extends StatelessWidget {
  final DateTime Function() now;

  const _Header({required this.now});

  @override
  Widget build(BuildContext context) {
    return MinuteTicker(
      builder:
          (context) => BlocSelector<
            DashboardBloc,
            DashboardState,
            ({String name, String? firstName, String? avatarUrl})
          >(
            selector:
                (state) => (
                  name: state.user?.fullName ?? '',
                  firstName: state.user?.firstName,
                  avatarUrl: avatarUrlOf(state.user),
                ),
            builder: (context, user) {
              return GestureDetector(
                key: const ValueKey('home-profile'),
                behavior: HitTestBehavior.opaque,
                onTap:
                    () => Navigator.push(
                      context,
                      CupertinoPageRoute(
                        builder: (context) => const ProfileScreen(),
                      ),
                    ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimensionCupertino,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              greetingFor(now()),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.haze,
                                fontSize: 14.sp,
                              ),
                            ),
                            Text(
                              user.name.isNotEmpty ? user.name : 'Welcome',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 18.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 12.w),
                      UserAvatar(
                        firstName: user.firstName,
                        avatarUrl: user.avatarUrl,
                        size: 46.r,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }
}

typedef _Totals =
    ({
      double balance,
      double monthIncome,
      double monthSpending,
      String currency,
    });

/// Whether Home's fox needs its own space under the month figures.
bool _foxBelow(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.15;

/// Total balance (all-time income minus spending) and this month's income and
/// spending, which open their lists.
///
/// The month figures follow the clock: a [MinuteTicker] checks the month
/// once a minute (and on resume), and a new month gives the selector a new
/// key, so it recomputes at a month rollover with no data change.
class _Balance extends StatelessWidget {
  final DateTime Function() now;

  const _Balance({required this.now});

  @override
  Widget build(BuildContext context) {
    return MinuteTicker(builder: (context) => _build(context, now()));
  }

  Widget _build(BuildContext context, DateTime current) {
    return BlocSelector<DashboardBloc, DashboardState, _Totals>(
      key: ValueKey((current.year, current.month)),
      selector: (state) {
        return (
          balance: state.totalBalance,
          monthIncome: state.monthIncomeAt(current),
          monthSpending: state.monthSpendingAt(current),
          currency: _currencyOf(state),
        );
      },
      builder: (context, t) {
        Widget figure(
          TransactionKind kind,
          String label,
          double value,
          String key,
          Color color,
        ) => Flexible(
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(kMinInteractiveDimensionCupertino),
            alignment: Alignment.centerLeft,
            onPressed: () => showTransactions(context, kind),
            child: SkyFigure(
              label: label,
              value: plainAmount(value, signed: value > 0),
              valueSemantics: formatMoney(value, currency: t.currency),
              valueKey: ValueKey(key),
              color: color,
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total balance',
              style: TextStyle(color: AppColors.haze, fontSize: 15.sp),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatMoney(t.balance, currency: t.currency),
                key: const ValueKey('home-total-balance'),
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 46.sp,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                ),
              ),
            ),
            SizedBox(height: 14.h),
            Padding(
              // At normal text sizes the fox sits beside the figures; with
              // large text the header leaves room for it underneath.
              padding: EdgeInsets.only(right: _foxBelow(context) ? 0 : 76.r),
              child: Row(
                children: [
                  figure(
                    TransactionKind.income,
                    'In this month',
                    t.monthIncome,
                    'home-month-income',
                    AppColors.auroraGreen,
                  ),
                  SizedBox(width: 28.w),
                  figure(
                    TransactionKind.spending,
                    'Out this month',
                    -t.monthSpending,
                    'home-month-spending',
                    AppColors.white,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The 4 most recent spendings as rows, or an empty state when there are
/// none.
class _RecentSpendings extends StatelessWidget {
  static const int count = 4;

  final DateTime Function() now;

  const _RecentSpendings({required this.now});

  @override
  Widget build(BuildContext context) {
    return MinuteTicker(
      builder:
          (context) => BlocSelector<
            DashboardBloc,
            DashboardState,
            ({List<SpendingEntity> spendings, String currency})
          >(
            selector:
                (state) => (
                  spendings: state.spendings,
                  currency: _currencyOf(state),
                ),
            builder: (context, data) {
              if (data.spendings.isEmpty) {
                return const EmptyState(
                  key: ValueKey('home-spendings-empty'),
                  asset: AppAssets.emptyWallet,
                  title: 'No spendings yet',
                  message: 'Spendings you add will show up here.',
                );
              }
              final recent = data.spendings.take(count).toList();
              final current = now();
              return Column(
                key: const ValueKey('home-spendings'),
                children: [
                  for (var i = 0; i < recent.length; i++)
                    _SpendingRow(
                      key: ValueKey('home-spending-${recent[i].id ?? i}'),
                      spending: recent[i],
                      currency: data.currency,
                      time: relativeTime(recent[i].date, now: current),
                    ),
                ],
              );
            },
          ),
    );
  }
}

class _SpendingRow extends StatelessWidget {
  final SpendingEntity spending;
  final String currency;
  final String time;

  const _SpendingRow({
    super.key,
    required this.spending,
    required this.currency,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    final title = spending.category.label;
    final description = spending.description?.trim() ?? '';
    final amount = formatMoney(-spending.amount, currency: currency);
    return Semantics(
      label: [
        title,
        if (description.isNotEmpty) description,
        amount,
        time,
      ].join(', '),
      excludeSemantics: true,
      child: MoneyRow(
        leading: IconCircle(
          background: spending.category.tint.background,
          child: spending.category.categoryIcon.build(
            size: 22.r,
            color: spending.category.tint.foreground,
          ),
        ),
        title: description.isNotEmpty ? description : title,
        subtitle: description.isNotEmpty ? '$title, $time' : time,
        amount: plainAmount(-spending.amount),
      ),
    );
  }
}

/// Spending per day of this calendar week (Monday to Sunday, today
/// highlighted), with the same chart and buckets as the Statistics Week view, so
/// its "See all" lands on matching figures.
class _WeekChart extends StatelessWidget {
  final DateTime Function() now;

  const _WeekChart({required this.now});

  @override
  Widget build(BuildContext context) {
    // The ticker moves the window on at midnight.
    return MinuteTicker(
      builder:
          (context) => BlocSelector<
            DashboardBloc,
            DashboardState,
            ({List<SpendingEntity> spendings, String currency})
          >(
            selector:
                (state) => (
                  spendings: state.spendings,
                  currency: _currencyOf(state),
                ),
            builder: (context, data) {
              final today = now();
              final week = StatsPeriod.containing(StatsPeriodKind.week, today);
              final buckets = spendingBuckets(data.spendings, week);
              final highlight = buckets.indexWhere((b) => b.contains(today));
              return ExpenseChart(
                key: const ValueKey('home-expense-chart'),
                buckets: buckets,
                currency: data.currency,
                title: 'spent so far',
                compact: true,
                highlightIndex: highlight < 0 ? null : highlight,
                emptyCaption: 'No spending this week yet',
              );
            },
          ),
    );
  }
}

/// Rebuilds [builder] once a minute and when the app comes back to the
/// foreground, so time-dependent text (the greeting, "5m ago") stays
/// current while Home sits open with no data change.
class MinuteTicker extends StatefulWidget {
  final WidgetBuilder builder;
  final Duration period;

  const MinuteTicker({
    super.key,
    required this.builder,
    this.period = const Duration(minutes: 1),
  });

  @override
  State<MinuteTicker> createState() => _MinuteTickerState();
}

class _MinuteTickerState extends State<MinuteTicker>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.period, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant MinuteTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) _start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
      _start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
