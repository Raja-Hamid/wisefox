import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';

/// One goal on the Savings tab: its icon, name and deadline, how far along
/// it is, and the saved amount of the target. An overdue goal says so in red
/// and a completed one has a green badge instead of its percentage.
class SavingsCard extends StatelessWidget {
  final SavingsCategory category;
  final String description;
  final double totalAmount;
  final double savedAmount;
  final DateTime deadline;
  final String currency;

  /// Opens the goal; `null` makes the card inert.
  final VoidCallback? onTap;

  /// Fixes "today" in tests.
  final DateTime? now;

  const SavingsCard({
    super.key,
    required this.description,
    required this.category,
    required this.totalAmount,
    required this.savedAmount,
    required this.deadline,
    this.currency = 'PKR',
    this.onTap,
    this.now,
  });

  static const Color overdueColor = AppColors.danger;

  /// Saved / total clamped to 0..1; 0 when the total is 0 or not finite.
  static double progressOf(double saved, double total) {
    if (!(total > 0) || !total.isFinite || !saved.isFinite) return 0;
    return (saved / total).clamp(0.0, 1.0);
  }

  /// A goal is completed once its (positive) target is reached.
  static bool isCompletedOf(double saved, double total) =>
      total > 0 && saved >= total;

  /// Whole calendar days from [now] to [deadline] (negative when past).
  static int daysLeft(DateTime deadline, DateTime now) {
    final d = deadline.toLocal();
    final n = now.toLocal();
    return DateTime.utc(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  }

  /// "143 days left", "1 day left", "Due today", or "Overdue".
  static String remainingLabel(DateTime deadline, DateTime now) {
    final days = daysLeft(deadline, now);
    if (days < 0) return 'Overdue';
    if (days == 0) return 'Due today';
    return days == 1 ? '1 day left' : '$days days left';
  }

  /// The line under a goal's name: "by 30 Apr 2027, 121 days left" or
  /// "Overdue since 30 Apr 2027".
  static String deadlineLabel(
    DateTime deadline,
    DateTime now, {
    required bool completed,
  }) {
    final date = shortDate(deadline);
    if (completed) return 'by $date';
    final days = daysLeft(deadline, now);
    if (days < 0) return 'Overdue since $date';
    if (days == 0) return 'by $date, due today';
    return 'by $date, ${remainingLabel(deadline, now)}';
  }

  @override
  Widget build(BuildContext context) {
    final today = now ?? DateTime.now();
    final completed = isCompletedOf(savedAmount, totalAmount);
    final overdue = !completed && daysLeft(deadline, today) < 0;
    final progress = progressOf(savedAmount, totalAmount);
    // Large text needs the width: the name may wrap, and the badge moves
    // under it.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final card = SnowCard(
      child: Column(
        children: [
          Row(
            children: [
              IconCircle(
                background: category.tint.background,
                child: category.categoryIcon.build(
                  size: 22.r,
                  color: category.tint.foreground,
                ),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      description,
                      maxLines: large ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      deadlineLabel(deadline, today, completed: completed),
                      key: const ValueKey('savings-card-due'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: overdue ? overdueColor : AppColors.muted,
                        fontSize: 13.sp,
                        fontWeight: overdue ? FontWeight.w600 : null,
                      ),
                    ),
                    if (completed && large) ...[
                      SizedBox(height: 6.h),
                      const _CompletedBadge(),
                    ],
                  ],
                ),
              ),
              if (completed && !large) ...[
                SizedBox(width: 10.w),
                const _CompletedBadge(),
              ] else if (!completed) ...[
                SizedBox(width: 10.w),
                Text(
                  '${(progress * 100).floor()}%',
                  maxLines: 1,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: 14.h),
          AuroraProgressBar(value: progress),
          SizedBox(height: 10.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatMoney(savedAmount, currency: currency),
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'of ${plainAmount(totalAmount)}',
                    style: TextStyle(color: AppColors.muted, fontSize: 13.sp),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class _CompletedBadge extends StatelessWidget {
  const _CompletedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('savings-card-completed'),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: AppColors.tintGreen,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        'Completed',
        style: TextStyle(
          color: AppColors.incomeText,
          fontSize: 12.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
