import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/cubit/contributions_cubit.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/saving_detail_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_card.dart';

/// The Savings tab: totals across all goals on the sky, then the active goals
/// (earliest deadline first) and a Completed section. Tapping a goal opens
/// [SavingDetailScreen] inside the tab. Change dialogs come from
/// DashboardFeedbackListener in the shell.
class SavingsScreen extends StatelessWidget {
  /// Fixes "now" in tests (days left / overdue).
  final DateTime Function()? clock;

  /// Builds the detail screen's cubit; defaults to `di<ContributionsCubit>()`.
  final ContributionsCubit Function()? createContributionsCubit;

  const SavingsScreen({super.key, this.clock, this.createContributionsCubit});

  /// Saved / total across [goals]; 0 when the total is 0.
  static double overallProgress(List<SavingEntity> goals) {
    final saved = goals.fold<double>(0, (s, g) => s + g.savedAmount);
    final total = goals.fold<double>(0, (s, g) => s + g.totalAmount);
    return SavingsCard.progressOf(saved, total);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DashboardBloc, DashboardState>(
      buildWhen:
          (previous, current) =>
              previous.savings != current.savings ||
              previous.user?.currency != current.user?.currency ||
              previous.hasData != current.hasData ||
              previous.status != current.status ||
              previous.loadError != current.loadError,
      builder: (context, state) {
        final currency = state.user?.currency ?? 'PKR';
        final active = <SavingEntity>[];
        final completed = <SavingEntity>[];
        for (final goal in state.savings) {
          (SavingsCard.isCompletedOf(goal.savedAmount, goal.totalAmount)
                  ? completed
                  : active)
              .add(goal);
        }
        int byDeadline(SavingEntity a, SavingEntity b) =>
            a.deadline.compareTo(b.deadline);
        active.sort(byDeadline);
        completed.sort(byDeadline);

        return AuroraPage(
          fox: true,
          onRefresh: () => _refresh(context),
          titleBar: AuroraTabTitle(
            'Savings',
            trailing: SkyPillButton(
              key: const ValueKey('savings-add'),
              label: 'New goal',
              onPressed: () => _add(context, currency),
            ),
          ),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 20.h),
              if (state.hasData)
                _Totals(state: state, currency: currency)
              else
                SizedBox(height: 118.h),
            ],
          ),
          slivers: [
            if (!state.hasData)
              AuroraFill(
                child: Center(
                  child:
                      state.status == DashboardStatus.failure
                          ? ErrorRetry(
                            message:
                                state.loadError ??
                                "Couldn't load your savings.",
                            onRetry:
                                () => context.read<DashboardBloc>().add(
                                  const DashboardRefreshed(),
                                ),
                          )
                          : const CupertinoActivityIndicator(),
                ),
              )
            else if (state.savings.isEmpty)
              AuroraFill(
                child: EmptyState(
                  key: const ValueKey('savings-empty'),
                  asset: AppAssets.flag,
                  title: 'No savings goals yet',
                  message: 'Set a target and a deadline to start saving.',
                  actionLabel: 'New goal',
                  onAction: () => _add(context, currency),
                ),
              )
            else ...[
              if (active.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(24.w, 10.h, 24.w, 6.h),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'Every goal is complete. Time for a new one?',
                      key: const ValueKey('savings-no-active'),
                      style: TextStyle(color: AppColors.muted, fontSize: 14.sp),
                    ),
                  ),
                )
              else
                _goalList(context, active, currency),
              if (completed.isNotEmpty) ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(24.w, 4.h, 24.w, 2.h),
                  sliver: const SliverToBoxAdapter(
                    child: SectionHeader(
                      'Completed',
                      key: ValueKey('savings-completed-title'),
                    ),
                  ),
                ),
                _goalList(context, completed, currency),
              ],
              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).bottom + 20.h,
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  /// The ticker keeps "days left" and "Overdue" right past midnight.
  Widget _goalList(
    BuildContext context,
    List<SavingEntity> goals,
    String currency,
  ) {
    return MinuteTicker(
      builder: (_) {
        final now = (clock ?? DateTime.now)();
        return SliverPadding(
          padding: EdgeInsets.fromLTRB(20.w, 6.h, 20.w, 0),
          sliver: SliverList.builder(
            itemCount: goals.length,
            itemBuilder: (_, index) {
              final goal = goals[index];
              return Padding(
                padding: EdgeInsets.only(bottom: 14.h),
                child: SavingsCard(
                  key: ValueKey('savings-goal-${goal.id}'),
                  description: goal.description,
                  category: goal.category,
                  savedAmount: goal.savedAmount,
                  totalAmount: goal.totalAmount,
                  deadline: goal.deadline,
                  currency: currency,
                  now: now,
                  onTap:
                      goal.id == null ? null : () => _open(context, goal.id!),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _open(BuildContext context, String id) {
    Navigator.of(
      context,
    ).push(SavingDetailScreen.route(id, createCubit: createContributionsCubit));
  }

  Future<void> _add(BuildContext context, String currency) async {
    final bloc = context.read<DashboardBloc>();
    final result = await SavingsBottomSheet.show(context, currency: currency);
    if (result != null) bloc.add(AddSavingRequested(entity: result));
  }

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<DashboardBloc>();
    final done = bloc.stream.firstWhere((state) => !state.isLoading);
    bloc.add(const DashboardRefreshed());
    try {
      await done.timeout(const Duration(seconds: 30));
    } on TimeoutException {
      // Leave the spinner; the list shows whatever arrived.
    } on StateError {
      // The bloc closed (signed out) before the fetch finished.
    }
  }
}

/// Everything saved so far, of every target together. The lines beside the
/// fox stop short of it.
class _Totals extends StatelessWidget {
  final DashboardState state;
  final String currency;

  const _Totals({required this.state, required this.currency});

  @override
  Widget build(BuildContext context) {
    final goals = state.savings;
    final total = goals.fold<double>(0, (s, g) => s + g.totalAmount);
    final count = goals.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Saved so far',
          style: TextStyle(color: AppColors.haze, fontSize: 15.sp),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatMoney(state.totalSaved, currency: currency),
            key: const ValueKey('savings-total-saved'),
            maxLines: 1,
            style: TextStyle(
              color: CupertinoColors.white,
              fontSize: 42.sp,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(right: 92.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  goals.isEmpty
                      ? 'No goals yet'
                      : 'of ${plainAmount(total)} across '
                          '$count ${count == 1 ? 'goal' : 'goals'}',
                  key: const ValueKey('savings-total-of'),
                  maxLines: 1,
                  style: TextStyle(color: AppColors.haze, fontSize: 14.sp),
                ),
              ),
              if (goals.isNotEmpty) ...[
                SizedBox(height: 14.h),
                _OverallProgress(
                  key: const ValueKey('savings-overall-progress'),
                  value: SavingsScreen.overallProgress(goals),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: 14.h),
      ],
    );
  }
}

/// A slim [AuroraProgressBar] for the sky, with the goal arc's faint track.
class _OverallProgress extends StatelessWidget {
  final double value;

  const _OverallProgress({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 6.h,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: CupertinoColors.white.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(100),
      ),
      child: FractionallySizedBox(
        widthFactor: value,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(100),
            gradient: const LinearGradient(
              colors: [
                AppColors.lilac,
                AppColors.glowTeal,
                AppColors.auroraGreen,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
