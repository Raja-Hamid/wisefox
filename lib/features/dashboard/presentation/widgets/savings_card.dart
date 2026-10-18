import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';

class SavingsCard extends StatelessWidget {
  final SavingsCategory category;
  final String description;
  final double totalAmount;
  final double savedAmount;
  final DateTime deadline;
  final String currency;
  final double height;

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
    required this.height,
    this.onTap,
    this.now,
  });

  /// Light red that stays readable on the card's blue gradient.
  static const Color overdueColor = Color(0xFFFF8A80);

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

  @override
  Widget build(BuildContext context) {
    final today = now ?? DateTime.now();
    final completed = isCompletedOf(savedAmount, totalAmount);
    final overdue = !completed && daysLeft(deadline, today) < 0;
    final card = Container(
      padding: EdgeInsets.all(15.r),
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20.r),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0165DD).withValues(alpha: 0.89),
            const Color(0xFF013677).withValues(alpha: 0.93),
          ],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: CupertinoColors.white,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 5.h),
                    Row(
                      children: [
                        Flexible(
                          child: Text.rich(
                            key: const ValueKey('savings-card-due'),
                            TextSpan(
                              text: 'Due ${shortDate(deadline)}',
                              children: [
                                if (!completed)
                                  TextSpan(
                                    text:
                                        ' · ${remainingLabel(deadline, today)}',
                                    style:
                                        overdue
                                            ? const TextStyle(
                                              color: overdueColor,
                                              fontWeight: FontWeight.w700,
                                            )
                                            : null,
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: CupertinoColors.white,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (completed) ...[
                          SizedBox(width: 8.w),
                          _CompletedBadge(),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: 10.w),
              Container(
                height: 40.r,
                width: 40.r,
                decoration: BoxDecoration(
                  color: AppColors.lightGreen.withValues(alpha: 0.19),
                  border: Border.all(
                    color: AppColors.lightGreen.withValues(alpha: 0.25),
                  ),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: EdgeInsets.all(8.r),
                  child: category.categoryIcon.build(
                    size: 22.r,
                    color: AppColors.lightGreen,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 20.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatMoney(savedAmount, currency: currency),
                    style: TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 10.w),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatMoney(totalAmount, currency: currency),
                    style: TextStyle(
                      color: AppColors.lightGreen,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(bottom: 10.h),
            child: LinearProgressIndicator(
              minHeight: 10.h,
              stopIndicatorRadius: 20.r,
              borderRadius: BorderRadius.circular(20.r),
              value: progressOf(savedAmount, totalAmount),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFA855F7),
              ),
            ),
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
  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('savings-card-completed'),
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: AppColors.lightGreen,
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Text(
        'Completed',
        style: TextStyle(
          color: AppColors.darkBlue,
          fontSize: 11.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
