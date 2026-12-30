import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/expense_chart.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/statistics_period_scope.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/gradient_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/income_card_preview.dart';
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

/// Daytime (sun icon) is 6:00-17:59; the moon shows otherwise.
bool isDaytime(DateTime now) => now.hour >= 6 && now.hour < 18;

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
        if (!state.hasData) {
          return CupertinoPageScaffold(
            backgroundColor: AppColors.eggWhite,
            child:
                state.status == DashboardStatus.failure
                    ? ErrorRetry(
                      message: state.loadError ?? "Couldn't load your data.",
                      onRetry: () => _retry(context),
                    )
                    : const Center(child: CupertinoActivityIndicator()),
          );
        }
        // SafeArea keeps scrolled content out from under the transparent
        // status bar (it clips there instead of drawing over the clock).
        return CupertinoPageScaffold(
          backgroundColor: AppColors.eggWhite,
          child: SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                CupertinoSliverRefreshControl(
                  onRefresh: () => _refresh(context),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    // The SafeArea already clears the status bar.
                    padding: EdgeInsets.fromLTRB(
                      20.w,
                      12.h,
                      20.w,
                      (kToolbarHeight * 0.75).h,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.status == DashboardStatus.failure)
                          Padding(
                            padding: EdgeInsets.only(bottom: 10.h),
                            child: ErrorRetry(
                              message:
                                  state.loadError ??
                                  "Couldn't refresh your data.",
                              onRetry: () => _retry(context),
                            ),
                          ),
                        _Header(now: _now),
                        SizedBox(height: 10.h),
                        _BalanceCard(now: _now),
                        SizedBox(height: 10.h),
                        _SectionTitle(
                          title: 'Your incomes',
                          onSeeAll:
                              () => showTransactions(
                                context,
                                TransactionKind.income,
                              ),
                        ),
                        _IncomeCarousel(now: _now),
                        SizedBox(height: 10.h),
                        _SectionTitle(
                          title: 'Recent spendings',
                          seeAllKey: const ValueKey('home-spendings-see-all'),
                          onSeeAll:
                              () => showTransactions(
                                context,
                                TransactionKind.spending,
                              ),
                        ),
                        _RecentSpendings(now: _now),
                        SizedBox(height: 10.h),
                        _SectionTitle(
                          title: 'Your expense chart',
                          seeAllKey: const ValueKey('home-chart-see-all'),
                          onSeeAll:
                              () =>
                                  showStatistics(context, StatsPeriodKind.week),
                        ),
                        _WeekChart(now: _now),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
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

/// Avatar, name and time-of-day greeting. Tapping the avatar or name opens
/// Profile inside the Home tab's navigator.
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
              final current = now();
              final day = isDaytime(current);
              return Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap:
                          () => Navigator.push(
                            context,
                            CupertinoPageRoute(
                              builder: (context) => const ProfileScreen(),
                            ),
                          ),
                      // At least 44 px tall, also where 48.r shrinks.
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: kMinInteractiveDimensionCupertino,
                        ),
                        child: Row(
                          children: [
                            UserAvatar(
                              firstName: user.firstName,
                              avatarUrl: user.avatarUrl,
                              size: 48.r,
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.name.isNotEmpty
                                        ? user.name
                                        : 'Welcome',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.black,
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    greetingFor(current),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.grey,
                                      fontSize: 12.sp,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.lightGreyish.withValues(alpha: 0.5),
                      border: Border.all(color: AppColors.offWhite),
                      shape: BoxShape.circle,
                    ),
                    padding: EdgeInsets.all(8.r),
                    child:
                        day
                            ? SvgPicture.asset(
                              AppAssets.sun,
                              key: const ValueKey('greeting-sun'),
                              width: 24.r,
                              height: 24.r,
                            )
                            : Icon(
                              CupertinoIcons.moon,
                              key: const ValueKey('greeting-moon'),
                              size: 24.r,
                              color: AppColors.darkBlue,
                            ),
                  ),
                ],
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
      double saved,
      String currency,
    });

/// Total Balance (all-time income minus spending), this month's income and
/// spending, and the total saved across goals.
///
/// The month figures follow the clock: a [MinuteTicker] checks the month
/// once a minute (and on resume), and a new month gives the selector a new
/// key, so it recomputes at a month rollover with no data change.
class _BalanceCard extends StatelessWidget {
  final DateTime Function() now;

  const _BalanceCard({required this.now});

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
          saved: state.totalSaved,
          currency: _currencyOf(state),
        );
      },
      builder: (context, t) {
        TextStyle label() => TextStyle(color: AppColors.white, fontSize: 12.sp);
        return GradientCard(
          // A minimum, not a fixed height: at large font sizes the card
          // grows instead of overflowing.
          minHeight: 270.h,
          padding: EdgeInsets.all(20.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Total Balance',
                style: TextStyle(color: AppColors.offWhite, fontSize: 20.sp),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatMoney(t.balance, currency: t.currency),
                  key: const ValueKey('home-total-balance'),
                  maxLines: 1,
                  style: TextStyle(
                    color: AppColors.offWhite,
                    fontSize: 45.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 20.w),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.4),
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.1),
                  ),
                  borderRadius: BorderRadius.circular(22.r),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This month',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Row(
                      children: [
                        Expanded(
                          child: _Figure(
                            label: 'Income',
                            labelStyle: label(),
                            value: formatMoney(
                              t.monthIncome,
                              currency: t.currency,
                              signed: true,
                            ),
                            valueKey: const ValueKey('home-month-income'),
                            color: AppColors.lightGreen,
                          ),
                        ),
                        SizedBox(
                          width: 25.w,
                          height: 35.h,
                          child: const VerticalDivider(
                            color: AppColors.white,
                            thickness: 1,
                          ),
                        ),
                        Expanded(
                          child: _Figure(
                            label: 'Spendings',
                            labelStyle: label(),
                            value: formatMoney(
                              -t.monthSpending,
                              currency: t.currency,
                            ),
                            valueKey: const ValueKey('home-month-spending'),
                            color: AppColors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 10.h),
              Row(
                children: [
                  SvgPicture.asset(
                    AppAssets.savings,
                    width: 16.r,
                    height: 16.r,
                    colorFilter: const ColorFilter.mode(
                      AppColors.offWhite,
                      BlendMode.srcIn,
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Text('Total saved ', style: label()),
                  Expanded(
                    child: Text(
                      formatMoney(t.saved, currency: t.currency),
                      key: const ValueKey('home-total-saved'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final TextStyle labelStyle;
  final String value;
  final Key valueKey;
  final Color color;

  const _Figure({
    required this.label,
    required this.labelStyle,
    required this.value,
    required this.valueKey,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: labelStyle),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            key: valueKey,
            maxLines: 1,
            style: TextStyle(color: color, fontSize: 18.sp),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final VoidCallback onSeeAll;
  final Key? seeAllKey;

  const _SectionTitle({
    required this.title,
    required this.onSeeAll,
    this.seeAllKey,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Ellipsized, so "See all" keeps its place at large font sizes.
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.black,
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        CupertinoButton(
          key: seeAllKey,
          padding: EdgeInsets.zero,
          onPressed: onSeeAll,
          child: Text(
            'See all',
            style: TextStyle(color: AppColors.linkPurple, fontSize: 12.sp),
          ),
        ),
      ],
    );
  }
}

/// The 5 most recent incomes, or an empty state when there are none.
class _IncomeCarousel extends StatelessWidget {
  static const int count = 5;

  final DateTime Function() now;

  const _IncomeCarousel({required this.now});

  @override
  Widget build(BuildContext context) {
    // `state.incomes` keeps its identity until the list changes, so this
    // only rebuilds when incomes (or the currency) change, plus once a
    // minute for the relative times.
    return MinuteTicker(
      builder:
          (context) => BlocSelector<
            DashboardBloc,
            DashboardState,
            ({List<IncomeEntity> incomes, String currency})
          >(
            selector:
                (state) => (
                  incomes: state.incomes,
                  currency: _currencyOf(state),
                ),
            builder: (context, data) {
              if (data.incomes.isEmpty) {
                return const EmptyState(
                  key: ValueKey('home-incomes-empty'),
                  asset: AppAssets.dollarCircle,
                  title: 'No incomes yet',
                  message: 'Incomes you add will show up here.',
                );
              }
              final recent = data.incomes.take(count).toList();
              final current = now();
              // What the cards' text (about 60.sp at 1x, with a two-line
              // title) gains at the user's text size, so large text never
              // overflows the fixed-height cards.
              final text = 60.sp;
              final growth =
                  MediaQuery.textScalerOf(context).scale(text) - text;
              return SizedBox(
                height: 160.h + growth,
                child: ListView.builder(
                  key: const ValueKey('home-incomes'),
                  scrollDirection: Axis.horizontal,
                  itemCount: recent.length,
                  padding: EdgeInsets.symmetric(vertical: 10.h),
                  itemBuilder: (context, index) {
                    final income = recent[index];
                    return Padding(
                      padding: EdgeInsets.only(right: 20.w),
                      child: IncomeCardPreview(
                        key: ValueKey('home-income-${income.id ?? index}'),
                        title: income.type.label,
                        icon: income.type.categoryIcon,
                        amount: formatMoney(
                          income.amount,
                          currency: data.currency,
                        ),
                        time: relativeTime(income.date, now: current),
                        height: 140.h + growth,
                        width: 140.w,
                      ),
                    );
                  },
                ),
              );
            },
          ),
    );
  }
}

/// The 3 most recent spendings as rows, or an empty state when there are
/// none.
class _RecentSpendings extends StatelessWidget {
  static const int count = 3;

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
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 6.h : 10.h),
                      child: _SpendingRow(
                        key: ValueKey('home-spending-${recent[i].id ?? i}'),
                        spending: recent[i],
                        currency: data.currency,
                        time: relativeTime(recent[i].date, now: current),
                      ),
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
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: AppColors.purple.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Container(
              width: 38.r,
              height: 38.r,
              padding: EdgeInsets.all(9.r),
              decoration: BoxDecoration(
                color: AppColors.purple.withValues(alpha: 0.13),
                shape: BoxShape.circle,
              ),
              child: spending.category.categoryIcon.build(
                size: 20.r,
                color: AppColors.purple,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description.isNotEmpty ? description : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.black,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    description.isNotEmpty ? '$title · $time' : time,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.grey, fontSize: 12.sp),
                  ),
                ],
              ),
            ),
            SizedBox(width: 10.w),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 130.w),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  amount,
                  maxLines: 1,
                  style: TextStyle(
                    color: AppColors.lightBlack,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Spending per day of this calendar week (Monday to Sunday, today in
/// green), with the same chart and buckets as the Statistics Week view, so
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
                title: 'Spent this week',
                highlightIndex: highlight < 0 ? null : highlight,
                emptyCaption: 'No spending this week yet',
                chartHeight: 130.h,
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
