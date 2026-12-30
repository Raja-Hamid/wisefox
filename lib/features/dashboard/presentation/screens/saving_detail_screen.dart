import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart' show LinearProgressIndicator;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/cubit/contributions_cubit.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/contribution_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/gradient_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_card.dart';

/// One savings goal: progress, what is left, a suggested monthly amount and
/// the contribution history, with Add money, Withdraw, Edit and Delete.
///
/// The goal is read from [DashboardState] by [savingId], so it follows
/// contributions and edits; when it disappears (deleted) the screen pops.
/// The history comes from a [ContributionsCubit] provided by [route].
class SavingDetailScreen extends StatelessWidget {
  final String savingId;

  /// Fixes "now" in tests.
  final DateTime Function()? clock;

  const SavingDetailScreen({super.key, required this.savingId, this.clock});

  /// A page route that provides a fresh [ContributionsCubit] (from [di]
  /// unless [createCubit] is given) and loads the history. Push it on the
  /// Savings tab's navigator so the tab bar stays.
  static Route<void> route(
    String savingId, {
    ContributionsCubit Function()? createCubit,
  }) {
    return CupertinoPageRoute<void>(
      builder:
          (_) => BlocProvider<ContributionsCubit>(
            create:
                (_) =>
                    (createCubit ?? () => di<ContributionsCubit>())()
                      ..load(savingId),
            child: SavingDetailScreen(savingId: savingId),
          ),
    );
  }

  /// Average months from [now] to [deadline], at least 1 (a deadline this
  /// month counts as one month).
  static int monthsLeft(DateTime deadline, DateTime now) {
    final days = SavingsCard.daysLeft(deadline, now);
    final months = (days / 30.4375).ceil();
    return months < 1 ? 1 : months;
  }

  /// What is left to reach [goal]'s target, rounded to whole cents (as the
  /// database stores amounts) and never negative.
  static double remainingOf(SavingEntity goal) {
    final cents =
        (goal.totalAmount * 100).round() - (goal.savedAmount * 100).round();
    return cents <= 0 ? 0 : cents / 100;
  }

  /// [remaining] spread over the months to the deadline; `null` when nothing
  /// is left or the deadline has passed.
  static double? suggestedPerMonth(
    double remaining,
    DateTime deadline,
    DateTime now,
  ) {
    if (!(remaining > 0)) return null;
    if (SavingsCard.daysLeft(deadline, now) < 0) return null;
    return remaining / monthsLeft(deadline, now);
  }

  SavingEntity? _find(DashboardState state) {
    for (final s in state.savings) {
      if (s.id == savingId) return s;
    }
    return null;
  }

  bool _deleted(DashboardState previous, DashboardState current) =>
      current.hasData && _find(previous) != null && _find(current) == null;

  /// A contribution to this goal landed (the action fired and the goal
  /// changed), so the history is stale.
  bool _contributed(DashboardState previous, DashboardState current) =>
      current.action?.kind == DashboardActionKind.contributed &&
      previous.action?.id != current.action?.id &&
      _find(previous) != _find(current);

  void _close(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DashboardBloc, DashboardState>(
      listenWhen: (p, c) => _deleted(p, c) || _contributed(p, c),
      listener: (context, state) {
        if (_find(state) == null) {
          _close(context);
        } else {
          context.read<ContributionsCubit>().refresh();
        }
      },
      buildWhen:
          (p, c) =>
              _find(p) != _find(c) ||
              p.user?.currency != c.user?.currency ||
              p.hasData != c.hasData,
      builder: (context, state) {
        final goal = _find(state);
        final currency = state.user?.currency ?? 'PKR';
        return CupertinoPageScaffold(
          backgroundColor: AppColors.eggWhite,
          navigationBar: CupertinoNavigationBar(
            backgroundColor: AppColors.eggWhite,
            border: null,
            middle: Text(
              goal?.description ?? 'Saving goal',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing:
                goal == null
                    ? null
                    : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CupertinoButton(
                          key: const ValueKey('saving-edit'),
                          padding: EdgeInsets.zero,
                          minimumSize: const Size.square(
                            kMinInteractiveDimensionCupertino,
                          ),
                          onPressed: () => _edit(context, goal, currency),
                          child: const Icon(
                            CupertinoIcons.pencil,
                            color: AppColors.darkBlue,
                            semanticLabel: 'Edit goal',
                          ),
                        ),
                        CupertinoButton(
                          key: const ValueKey('saving-delete'),
                          padding: EdgeInsets.zero,
                          minimumSize: const Size.square(
                            kMinInteractiveDimensionCupertino,
                          ),
                          onPressed: () => _delete(context, goal),
                          child: const Icon(
                            CupertinoIcons.trash,
                            color: CupertinoColors.systemRed,
                            semanticLabel: 'Delete goal',
                          ),
                        ),
                      ],
                    ),
          ),
          child: SafeArea(
            bottom: false,
            child:
                goal == null
                    ? Center(
                      child:
                          state.hasData
                              ? const EmptyState(
                                icon: CupertinoIcons.search,
                                title: 'Goal not found',
                                message: 'It may have been deleted.',
                              )
                              : const CupertinoActivityIndicator(),
                    )
                    : _Body(goal: goal, currency: currency, clock: clock),
          ),
        );
      },
    );
  }

  Future<void> _edit(
    BuildContext context,
    SavingEntity goal,
    String currency,
  ) async {
    final bloc = context.read<DashboardBloc>();
    final result = await SavingsBottomSheet.show(
      context,
      initial: goal,
      currency: currency,
    );
    // An unchanged goal needs no round trip.
    if (result != null && result != goal) {
      bloc.add(UpdateSavingRequested(entity: result));
    }
  }

  Future<void> _delete(BuildContext context, SavingEntity goal) async {
    final bloc = context.read<DashboardBloc>();
    final confirmed = await DialogHelpers.showConfirm(
      context,
      title: 'Delete goal?',
      message:
          '"${goal.description}" and its contribution history will be '
          'removed. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed && goal.id != null) {
      // The screen pops once the goal is gone from the state; a failed
      // delete keeps it open (the shell shows the error).
      bloc.add(DeleteSavingRequested(id: goal.id!));
    }
  }
}

class _Body extends StatelessWidget {
  final SavingEntity goal;
  final String currency;
  final DateTime Function()? clock;

  const _Body({required this.goal, required this.currency, this.clock});

  @override
  Widget build(BuildContext context) {
    final now = (clock ?? DateTime.now)();
    // Rounded to cents: a raw double difference (150.7 - 100.5 =
    // 50.19999999999999) would cap Add money just below the real remainder.
    final remaining = SavingDetailScreen.remainingOf(goal);
    final progress = SavingsCard.progressOf(goal.savedAmount, goal.totalAmount);
    final completed = SavingsCard.isCompletedOf(
      goal.savedAmount,
      goal.totalAmount,
    );
    final overdue = !completed && SavingsCard.daysLeft(goal.deadline, now) < 0;
    final perMonth = SavingDetailScreen.suggestedPerMonth(
      remaining,
      goal.deadline,
      now,
    );

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverRefreshControl(
          onRefresh: () => context.read<ContributionsCubit>().refresh(),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 0),
          sliver: SliverList.list(
            children: [
              GradientCard(
                // A minimum, so the card grows on short screens and at large
                // font sizes instead of overflowing.
                minHeight: 230.h,
                padding: EdgeInsets.all(20.r),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      height: 48.r,
                      width: 48.r,
                      decoration: BoxDecoration(
                        color: AppColors.lightGreen.withValues(alpha: 0.19),
                        border: Border.all(
                          color: AppColors.lightGreen.withValues(alpha: 0.25),
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(10.r),
                        child: goal.category.categoryIcon.build(
                          size: 24.r,
                          color: AppColors.lightGreen,
                        ),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatMoney(goal.savedAmount, currency: currency),
                        key: const ValueKey('saving-detail-saved'),
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.lightGreyish,
                          fontSize: 32.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SizedBox(height: 4.h),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'of ${formatMoney(goal.totalAmount, currency: currency)}'
                        ' · ${(progress * 100).floor()}%',
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.offWhite,
                          fontSize: 14.sp,
                        ),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    LinearProgressIndicator(
                      key: const ValueKey('saving-detail-progress'),
                      minHeight: 10.h,
                      borderRadius: BorderRadius.circular(20.r),
                      value: progress,
                      backgroundColor: AppColors.white.withValues(alpha: 0.3),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.lightGreen,
                      ),
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      completed
                          ? 'Completed · Due ${shortDate(goal.deadline)}'
                          : 'Due ${shortDate(goal.deadline)} · '
                              '${SavingsCard.remainingLabel(goal.deadline, now)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color:
                            overdue
                                ? SavingsCard.overdueColor
                                : AppColors.offWhite,
                        fontSize: 13.sp,
                        fontWeight: overdue ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      key: const ValueKey('saving-detail-remaining'),
                      label: 'Remaining',
                      value: formatMoney(remaining, currency: currency),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _StatTile(
                      key: const ValueKey('saving-detail-per-month'),
                      label: 'Suggested per month',
                      value:
                          completed
                              ? 'Goal reached'
                              : perMonth == null
                              ? (overdue ? 'Overdue' : '-')
                              : formatMoney(perMonth, currency: currency),
                      valueColor:
                          overdue && !completed
                              ? CupertinoColors.systemRed
                              : null,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      key: const ValueKey('saving-add-money'),
                      label: 'Add money',
                      icon: CupertinoIcons.plus_circle,
                      filled: true,
                      onPressed:
                          remaining > 0
                              ? () => _contribute(context, false, remaining)
                              : null,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _ActionButton(
                      key: const ValueKey('saving-withdraw'),
                      label: 'Withdraw',
                      icon: CupertinoIcons.minus_circle,
                      filled: false,
                      onPressed:
                          goal.savedAmount > 0
                              ? () =>
                                  _contribute(context, true, goal.savedAmount)
                              : null,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 24.h),
              Text(
                'History',
                style: TextStyle(
                  color: AppColors.black,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 10.h),
            ],
          ),
        ),
        _History(currency: currency, now: now),
        SliverToBoxAdapter(child: SizedBox(height: 40.h)),
      ],
    );
  }

  Future<void> _contribute(
    BuildContext context,
    bool isWithdrawal,
    double max,
  ) async {
    final bloc = context.read<DashboardBloc>();
    final entry = await ContributionSheet.show(
      context,
      isWithdrawal: isWithdrawal,
      maxAmount: max,
      currency: currency,
    );
    if (entry == null || goal.id == null) return;
    bloc.add(
      SavingContributed(
        savingId: goal.id!,
        amount: isWithdrawal ? -entry.amount : entry.amount,
        date: entry.date,
        note: entry.note,
      ),
    );
  }
}

class _History extends StatelessWidget {
  final String currency;
  final DateTime now;

  const _History({required this.currency, required this.now});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ContributionsCubit, ContributionsState>(
      builder: (context, state) {
        Widget single(Widget child) => SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
          sliver: SliverToBoxAdapter(child: child),
        );

        if (!state.hasData) {
          if (state.status == ContributionsStatus.failure) {
            return single(
              ErrorRetry(
                key: const ValueKey('contributions-error'),
                message: state.error ?? "Couldn't load the history.",
                onRetry: () => context.read<ContributionsCubit>().refresh(),
              ),
            );
          }
          return single(
            const Center(
              key: ValueKey('contributions-loading'),
              child: CupertinoActivityIndicator(),
            ),
          );
        }
        if (state.contributions.isEmpty) {
          return single(
            const EmptyState(
              key: ValueKey('contributions-empty'),
              icon: CupertinoIcons.clock,
              title: 'No contributions yet',
              message: 'Money you add or withdraw shows up here.',
            ),
          );
        }
        final items = state.contributions;
        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          sliver: SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => SizedBox(height: 10.h),
            itemBuilder:
                (context, index) => _ContributionRow(
                  contribution: items[index],
                  currency: currency,
                  now: now,
                ),
          ),
        );
      },
    );
  }
}

class _ContributionRow extends StatelessWidget {
  final SavingContributionEntity contribution;
  final String currency;
  final DateTime now;

  const _ContributionRow({
    required this.contribution,
    required this.currency,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final withdrawal = contribution.isWithdrawal;
    final color = withdrawal ? CupertinoColors.systemRed : AppColors.green;
    final note = contribution.note?.trim();
    return Container(
      key: ValueKey('contribution-${contribution.id}'),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(15.r),
        border: Border.all(color: AppColors.darkGrey.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Icon(
            withdrawal
                ? CupertinoIcons.arrow_up_circle
                : CupertinoIcons.arrow_down_circle,
            color: color,
            size: 26.r,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  note != null && note.isNotEmpty
                      ? note
                      : (withdrawal ? 'Withdrawal' : 'Deposit'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.black,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  relativeTime(contribution.date, now: now),
                  style: TextStyle(color: AppColors.darkGrey, fontSize: 12.sp),
                ),
              ],
            ),
          ),
          SizedBox(width: 10.w),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatMoney(
                    contribution.amount,
                    currency: currency,
                    signed: true,
                  ),
                  style: TextStyle(
                    color: color,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _StatTile({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(15.r),
        border: Border.all(color: AppColors.darkGrey.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.darkGrey, fontSize: 12.sp),
          ),
          SizedBox(height: 6.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: valueColor ?? AppColors.darkBlue,
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool filled;
  final VoidCallback? onPressed;

  const _ActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.filled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fg =
        filled
            ? AppColors.white
            : (enabled ? AppColors.linkPurple : AppColors.darkGrey);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        decoration: BoxDecoration(
          color: filled ? AppColors.purple : null,
          border: filled ? null : Border.all(color: fg),
          borderRadius: BorderRadius.circular(25.r),
        ),
        child: CupertinoButton(
          padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 8.w),
          onPressed: onPressed,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: fg, size: 18.r),
              SizedBox(width: 6.w),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
