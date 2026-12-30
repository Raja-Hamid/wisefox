import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/aurora_sky.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/glass.dart';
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
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/contribution_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_card.dart';

/// One savings goal: its progress as an arc of northern lights over the fox,
/// what is left, a suggested monthly amount and the contribution history, with
/// Add money, Withdraw, Edit and Delete.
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
        if (goal == null) {
          return AuroraPage(
            titleBar: const AuroraTitleBar(title: 'Savings goal'),
            slivers: [
              AuroraFill(
                child: Center(
                  child:
                      state.hasData
                          ? const EmptyState(
                            icon: CupertinoIcons.search,
                            title: 'Goal not found',
                            message: 'It may have been deleted.',
                          )
                          : const CupertinoActivityIndicator(),
                ),
              ),
            ],
          );
        }
        return _GoalPage(
          goal: goal,
          currency: currency,
          clock: clock,
          onEdit: () => _edit(context, goal, currency),
          onDelete: () => _delete(context, goal),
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

class _GoalPage extends StatelessWidget {
  final SavingEntity goal;
  final String currency;
  final DateTime Function()? clock;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _GoalPage({
    required this.goal,
    required this.currency,
    required this.onEdit,
    required this.onDelete,
    this.clock,
  });

  DateTime _now() => (clock ?? DateTime.now)();

  @override
  Widget build(BuildContext context) {
    // Rounded to cents: a raw double difference (150.7 - 100.5 =
    // 50.19999999999999) would cap Add money just below the real remainder.
    final remaining = SavingDetailScreen.remainingOf(goal);
    final completed = SavingsCard.isCompletedOf(
      goal.savedAmount,
      goal.totalAmount,
    );
    final buttons = [
      // A finished goal has nothing left to add.
      if (!completed || remaining > 0)
        AuroraButton(
          key: const ValueKey('saving-add-money'),
          label: 'Add money',
          onPressed:
              remaining > 0
                  ? () => _contribute(context, false, remaining)
                  : null,
        ),
      AuroraButton(
        key: const ValueKey('saving-withdraw'),
        label: 'Withdraw',
        style: AuroraButtonStyle.secondary,
        onPressed:
            goal.savedAmount > 0
                ? () => _contribute(context, true, goal.savedAmount)
                : null,
      ),
    ];
    // Side by side, "Withdraw" would break mid-word at the largest text sizes.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.4;

    return AuroraPage(
      fox: true,
      foxX: .5,
      foxWidth: GoalArc.foxWidth,
      onRefresh: () => context.read<ContributionsCubit>().refresh(),
      headerPadding: EdgeInsets.fromLTRB(
        24.w,
        MediaQuery.paddingOf(context).top + 10.h,
        24.w,
        0,
      ),
      titleBar: AuroraTitleBar(
        title: goal.description,
        actions: [
          SkyIconButton(
            key: const ValueKey('saving-edit'),
            icon: CupertinoIcons.pencil,
            semanticLabel: 'Edit goal',
            onPressed: onEdit,
          ),
          SkyIconButton(
            key: const ValueKey('saving-delete'),
            icon: CupertinoIcons.trash,
            color: AppColors.dangerOnSky,
            semanticLabel: 'Delete goal',
            onPressed: onDelete,
          ),
        ],
      ),
      header: Column(
        children: [
          MinuteTicker(
            builder:
                (_) => _Deadline(goal: goal, completed: completed, now: _now()),
          ),
          SizedBox(height: 30.h),
          GoalArc(
            key: const ValueKey('saving-detail-progress'),
            value: SavingsCard.progressOf(goal.savedAmount, goal.totalAmount),
            saved: plainAmount(goal.savedAmount),
            savedKey: const ValueKey('saving-detail-saved'),
            target: formatMoney(goal.totalAmount, currency: currency),
          ),
        ],
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(24.w, 16.h, 24.w, 0),
          sliver: SliverList.list(
            children: [
              if (completed)
                const _GoalReached()
              else
                MinuteTicker(
                  builder:
                      (_) =>
                          _Facts(goal: goal, remaining: remaining, now: _now()),
                ),
              SizedBox(height: 22.h),
              if (buttons.length == 1)
                buttons.single
              else if (stacked)
                Column(
                  children: [buttons[0], SizedBox(height: 10.h), buttons[1]],
                )
              else
                Row(
                  children: [
                    Expanded(child: buttons[0]),
                    SizedBox(width: 12.w),
                    Expanded(child: buttons[1]),
                  ],
                ),
              SizedBox(height: 18.h),
              const SectionHeader('History'),
            ],
          ),
        ),
        MinuteTicker(builder: (_) => _History(now: _now())),
        SliverToBoxAdapter(
          child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24.h),
        ),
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
  final DateTime now;

  const _History({required this.now});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ContributionsCubit, ContributionsState>(
      builder: (context, state) {
        Widget single(Widget child) => SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 24.w),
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
          padding: EdgeInsets.symmetric(horizontal: 24.w),
          sliver: SliverList.builder(
            itemCount: items.length,
            itemBuilder:
                (_, index) =>
                    _ContributionRow(contribution: items[index], now: now),
          ),
        );
      },
    );
  }
}

/// Money in is green, money taken out is ink.
class _ContributionRow extends StatelessWidget {
  final SavingContributionEntity contribution;
  final DateTime now;

  const _ContributionRow({required this.contribution, required this.now});

  @override
  Widget build(BuildContext context) {
    final withdrawal = contribution.isWithdrawal;
    final note = contribution.note?.trim() ?? '';
    return MoneyRow(
      key: ValueKey('contribution-${contribution.id}'),
      leading: IconCircle(
        background: withdrawal ? AppColors.tintGrey : AppColors.tintGreen,
        child: Icon(
          withdrawal ? CupertinoIcons.arrow_up : CupertinoIcons.arrow_down,
          color: withdrawal ? AppColors.onTintGrey : AppColors.incomeText,
          size: 20.r,
        ),
      ),
      title: note.isNotEmpty ? note : (withdrawal ? 'Withdrawal' : 'Deposit'),
      subtitle: relativeTime(contribution.date, now: now),
      amount: plainAmount(contribution.amount, signed: true),
      amountColor: withdrawal ? AppColors.ink : AppColors.incomeText,
    );
  }
}

/// The goal's category icon and deadline, under the title.
class _Deadline extends StatelessWidget {
  final SavingEntity goal;
  final bool completed;
  final DateTime now;

  const _Deadline({
    required this.goal,
    required this.completed,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final overdue = !completed && SavingsCard.daysLeft(goal.deadline, now) < 0;
    final color = overdue ? AppColors.dangerOnSky : AppColors.haze;
    final date = shortDate(goal.deadline);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        goal.category.categoryIcon.build(
          size: MediaQuery.textScalerOf(context).scale(16.sp),
          color: color,
        ),
        SizedBox(width: 6.w),
        Flexible(
          child: Text(
            overdue ? 'Overdue since $date' : 'by $date',
            key: const ValueKey('saving-detail-deadline'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 14.sp,
              fontWeight: overdue ? FontWeight.w700 : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// What is left to save, the time left, and the amount a month that gets
/// there. An overdue goal has no monthly amount.
class _Facts extends StatelessWidget {
  final SavingEntity goal;
  final double remaining;
  final DateTime now;

  const _Facts({
    required this.goal,
    required this.remaining,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final days = SavingsCard.daysLeft(goal.deadline, now);
    final perMonth = SavingDetailScreen.suggestedPerMonth(
      remaining,
      goal.deadline,
      now,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Fact(
            key: const ValueKey('saving-detail-remaining'),
            value: plainAmount(remaining),
            label: 'to go',
          ),
        ),
        SizedBox(width: 14.w),
        Expanded(
          child: _Fact(
            key: const ValueKey('saving-detail-days'),
            value: switch (days.abs()) {
              0 => 'Today',
              1 => '1 day',
              final n => '$n days',
            },
            label:
                days < 0
                    ? 'overdue'
                    : days == 0
                    ? 'deadline'
                    : 'left',
            color: days < 0 ? AppColors.danger : AppColors.ink,
          ),
        ),
        if (perMonth != null) ...[
          SizedBox(width: 14.w),
          Expanded(
            child: _Fact(
              key: const ValueKey('saving-detail-per-month'),
              value: plainAmount(perMonth),
              label: 'a month',
            ),
          ),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _Fact({
    super.key,
    required this.value,
    required this.label,
    this.color = AppColors.ink,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 17.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.muted, fontSize: 13.sp),
          ),
        ],
      ),
    );
  }
}

/// Replaces the facts once the target is reached.
class _GoalReached extends StatelessWidget {
  const _GoalReached();

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('saving-detail-reached'),
      children: [
        Text(
          'Goal reached',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.incomeText,
            fontSize: 20.sp,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          'You saved the full amount.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, fontSize: 14.sp),
        ),
      ],
    );
  }
}

/// A semicircle of northern lights, filled to [value] (0-1), with the [saved]
/// amount and its share of [target] inside. It ends where the fox of an
/// [AuroraSky] sits: use it as the end of the sky's child, with the fox in
/// the middle and [foxWidth] wide.
///
/// The arc grows on first show and whenever [value] changes, unless the
/// system asks for no animations.
class GoalArc extends StatelessWidget {
  final double value;
  final String saved;
  final Key? savedKey;
  final String target;

  const GoalArc({
    super.key,
    required this.value,
    required this.saved,
    required this.target,
    this.savedKey,
  });

  static double get foxWidth => 74.r;

  /// Larger text gets a larger arc, up to the full width, since the text has
  /// to fit inside it.
  static const double _maxGrowth = 1.6;

  @override
  Widget build(BuildContext context) {
    final growth = MediaQuery.textScalerOf(
      context,
    ).scale(1).clamp(1, _maxGrowth);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stroke = 16.r;
        final radius = math.min(
          138.r * growth,
          (constraints.maxWidth - stroke) / 2,
        );
        // The arc's ends stop just above the snow, and the fox (which sits in
        // the snow's dip) reaches foxTop above the line between them.
        final below = 26.r;
        final foxTop =
            foxWidth * 101 / 88 -
            AuroraPainter.snowOffset(.5, 40.h) -
            4.h -
            below;
        // The text block, between the fox and the arc. A line [y] above the
        // centre can be as wide as the chord there.
        final inner = radius - stroke / 2 - 6.r;
        double chord(double y) => 2 * math.sqrt(inner * inner - y * y);
        final textBottom = foxTop + 6.r;
        final textTop = inner * .84;
        final labelHeight = (textTop - textBottom) * .32;
        final amountHeight = (textTop - textBottom) - labelHeight;

        return SizedBox(
          width: radius * 2 + stroke,
          height: radius + stroke / 2 + below,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: _AnimatedArc(
                    value: value,
                    radius: radius,
                    stroke: stroke,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: below + textBottom,
                child: Column(
                  children: [
                    SizedBox(
                      width: chord(textTop),
                      height: amountHeight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomCenter,
                        child: Text(
                          saved,
                          key: savedKey,
                          maxLines: 1,
                          style: TextStyle(
                            color: CupertinoColors.white,
                            fontSize: 36.sp,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: chord(textTop - amountHeight),
                      height: labelHeight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child: Text(
                          '${(value * 100).floor()}% of $target',
                          maxLines: 1,
                          style: TextStyle(
                            // Not haze: the ribbon of light passes behind this.
                            color: CupertinoColors.white,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnimatedArc extends StatelessWidget {
  final double value;
  final double radius;
  final double stroke;

  const _AnimatedArc({
    required this.value,
    required this.radius,
    required this.stroke,
  });

  @override
  Widget build(BuildContext context) {
    // Always the same widget, so turning animations off and on again doesn't
    // replay the first one.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder:
          (context, value, _) => CustomPaint(
            painter: GoalArcPainter(
              value: value,
              radius: radius,
              stroke: stroke,
            ),
          ),
    );
  }
}

/// Paints the faint track, the filled part in aurora colours and its glow.
/// The arc hangs from the top of the canvas.
class GoalArcPainter extends CustomPainter {
  final double value;
  final double radius;
  final double stroke;

  const GoalArcPainter({
    required this.value,
    required this.radius,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, radius + stroke / 2),
      radius: radius,
    );
    Paint line() =>
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke;
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      line()..color = CupertinoColors.white.withValues(alpha: .17),
    );
    final sweep = math.pi * value.clamp(0, 1);
    if (sweep <= 0) return;

    // The colours run along the filled part. The gradient starts a cap's
    // width before it, which keeps its seam outside the rounded ends.
    final cap = stroke / radius;
    // Opacity goes in the colours, not a ColorFilter (see AuroraPainter).
    Shader lights(double opacity) => SweepGradient(
      endAngle: sweep + 2 * cap,
      colors: [
        for (final color in const [
          AppColors.lilac,
          AppColors.glowTeal,
          AppColors.glowTeal,
          AppColors.auroraGreen,
        ])
          color.withValues(alpha: opacity),
      ],
      stops: const [0, .5, .72, 1],
      transform: GradientRotation(math.pi - cap),
    ).createShader(rect);
    canvas.drawArc(
      rect,
      math.pi,
      sweep,
      false,
      line()
        ..shader = lights(.55)
        ..strokeWidth = stroke * 1.5
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * .8),
    );
    canvas.drawArc(rect, math.pi, sweep, false, line()..shader = lights(1));
  }

  @override
  bool shouldRepaint(GoalArcPainter old) =>
      old.value != value || old.radius != radius || old.stroke != stroke;
}
