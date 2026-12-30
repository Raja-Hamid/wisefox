import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
import 'package:wisefox/features/dashboard/presentation/screens/saving_detail_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/gradient_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_card.dart';

/// The Savings tab: totals across all goals, then Active goals (earliest
/// deadline first) and Completed ones. Tapping a goal opens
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
        final now = (clock ?? DateTime.now)();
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
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 0),
                  sliver: SliverToBoxAdapter(
                    child: _Header(state: state, currency: currency),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 10.h),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const _SectionTitle('My Active Savings'),
                        CupertinoButton(
                          key: const ValueKey('savings-add'),
                          padding: EdgeInsets.zero,
                          onPressed: () => _add(context, currency),
                          child: Text(
                            '+ Add New',
                            style: TextStyle(
                              color: AppColors.linkPurple,
                              fontSize: 12.sp,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!state.hasData)
                  SliverFillRemaining(
                    hasScrollBody: false,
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
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      key: const ValueKey('savings-empty'),
                      asset: AppAssets.savings,
                      title: 'No savings goals yet',
                      message: 'Set a target and a deadline to start saving.',
                      actionLabel: 'Add a goal',
                      onAction: () => _add(context, currency),
                    ),
                  )
                else ...[
                  if (active.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20.w,
                          vertical: 10.h,
                        ),
                        child: Text(
                          'Every goal is complete. Add a new one!',
                          key: const ValueKey('savings-no-active'),
                          style: TextStyle(
                            color: AppColors.darkGrey,
                            fontSize: 13.sp,
                          ),
                        ),
                      ),
                    ),
                  _goalList(context, active, currency, now),
                  if (completed.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 10.h),
                      sliver: const SliverToBoxAdapter(
                        child: _SectionTitle(
                          'Completed',
                          key: ValueKey('savings-completed-title'),
                        ),
                      ),
                    ),
                    _goalList(context, completed, currency, now),
                  ],
                ],
                SliverToBoxAdapter(child: SizedBox(height: 20.h)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _goalList(
    BuildContext context,
    List<SavingEntity> goals,
    String currency,
    DateTime now,
  ) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      sliver: SliverList.builder(
        itemCount: goals.length,
        itemBuilder: (context, index) {
          final goal = goals[index];
          return Padding(
            padding: EdgeInsets.only(bottom: 20.h),
            child: SavingsCard(
              key: ValueKey('savings-goal-${goal.id}'),
              description: goal.description,
              category: goal.category,
              savedAmount: goal.savedAmount,
              totalAmount: goal.totalAmount,
              deadline: goal.deadline,
              currency: currency,
              height: 175.h,
              now: now,
              onTap: goal.id == null ? null : () => _open(context, goal.id!),
            ),
          );
        },
      ),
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

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.black,
        fontSize: 15.sp,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final DashboardState state;
  final String currency;

  const _Header({required this.state, required this.currency});

  @override
  Widget build(BuildContext context) {
    final goals = state.savings;
    final total = goals.fold<double>(0, (s, g) => s + g.totalAmount);
    final count = goals.length;
    return GradientCard(
      // A minimum, so the card grows on short screens and at large
      // font sizes instead of overflowing.
      minHeight: 280.h,
      padding: EdgeInsets.all(20.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Savings',
            style: TextStyle(
              color: AppColors.offWhite,
              fontSize: 28.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 20.h),
          Container(
            height: 60.r,
            width: 60.r,
            decoration: BoxDecoration(
              color: AppColors.lightGreen.withValues(alpha: 0.19),
              border: Border.all(
                color: AppColors.lightGreen.withValues(alpha: 0.25),
              ),
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: EdgeInsets.all(8.r),
              child: SvgPicture.asset(
                AppAssets.savings,
                colorFilter: const ColorFilter.mode(
                  AppColors.lightGreen,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
          SizedBox(height: 20.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatMoney(state.totalSaved, currency: currency),
              key: const ValueKey('savings-total-saved'),
              maxLines: 1,
              style: TextStyle(
                color: AppColors.lightGreyish,
                fontSize: 38.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: 4.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'of ${formatMoney(total, currency: currency)} across '
              '$count ${count == 1 ? 'goal' : 'goals'}',
              key: const ValueKey('savings-total-of'),
              maxLines: 1,
              style: TextStyle(color: AppColors.offWhite, fontSize: 14.sp),
            ),
          ),
          SizedBox(height: 14.h),
          LinearProgressIndicator(
            key: const ValueKey('savings-overall-progress'),
            minHeight: 8.h,
            borderRadius: BorderRadius.circular(20.r),
            value: SavingsScreen.overallProgress(goals),
            backgroundColor: AppColors.white.withValues(alpha: 0.3),
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppColors.lightGreen,
            ),
          ),
        ],
      ),
    );
  }
}
