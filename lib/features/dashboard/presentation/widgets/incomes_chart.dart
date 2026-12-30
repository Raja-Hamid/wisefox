import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

/// The period's income total and its top [shown] sources, each with a
/// share bar, plus "+N more · Rs. 20,000 (1.6%)" for the other sources
/// together, so the rows always account for the whole total.
class IncomesChart extends StatelessWidget {
  static const int shown = 3;

  /// From `incomeBySource`: largest first, percents adding up to 100.
  final List<CategoryShare<IncomeType>> shares;
  final String currency;

  /// Shown instead of the rows when [shares] is empty.
  final String emptyMessage;

  const IncomesChart({
    super.key,
    required this.shares,
    required this.currency,
    this.emptyMessage = 'No income in this period',
  });

  /// The total and the share (tenths summed, so it matches the printed
  /// percents) of the sources after the top [shown].
  static ({int count, double amount, double percent}) restOf(
    List<CategoryShare<IncomeType>> shares,
  ) {
    final rest = shares.skip(shown);
    return (
      count: rest.length,
      amount: rest.fold<double>(0, (s, e) => s + e.amount),
      percent: rest.fold<int>(0, (s, e) => s + (e.percent * 10).round()) / 10,
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = shares.fold<double>(0, (s, e) => s + e.amount);
    final top = shares.take(shown).toList();
    final rest = restOf(shares);
    return StatsCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Incomes',
            style: TextStyle(
              color: AppColors.lightGreen,
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 4.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(total, currency: currency),
              key: const ValueKey('incomes-total'),
              maxLines: 1,
              style: TextStyle(
                color: AppColors.white,
                fontSize: 20.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(height: 12.h),
          if (top.isEmpty)
            Text(
              emptyMessage,
              key: const ValueKey('incomes-empty'),
              style: TextStyle(color: AppColors.offWhite, fontSize: 13.sp),
            )
          else
            for (var i = 0; i < top.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10.h),
                child: SourceShareRow(
                  key: ValueKey('income-source-${top[i].category.name}'),
                  share: top[i],
                  currency: currency,
                ),
              ),
          if (rest.count > 0)
            Padding(
              padding: EdgeInsets.only(top: 10.h),
              child: Text(
                '+${rest.count} more · '
                '${formatMoney(rest.amount, currency: currency)} '
                '(${formatPercent(rest.percent)})',
                key: const ValueKey('incomes-more'),
                style: TextStyle(
                  color: AppColors.offWhite,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One income source: icon, name, amount, percent and a bar filled to the
/// source's share.
class SourceShareRow extends StatelessWidget {
  final CategoryShare<IncomeType> share;
  final String currency;

  const SourceShareRow({
    super.key,
    required this.share,
    required this.currency,
  });

  /// The bar's fill, 0 to 1.
  static double fillOf(double percent) => (percent / 100).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final name = share.category.label;
    final percent = formatPercent(share.percent);
    return Container(
      padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 10.w),
      decoration: BoxDecoration(
        color: AppColors.offWhite.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              share.category.categoryIcon.build(
                size: 16.r,
                color: AppColors.white,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: NameAndAmount(
                  name: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  amount: Text(
                    formatMoney(share.amount, currency: currency),
                    maxLines: 1,
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30.r),
                  child: Container(
                    height: 6.h,
                    color: AppColors.white.withValues(alpha: 0.2),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      key: ValueKey('income-source-bar-${share.category.name}'),
                      widthFactor: fillOf(share.percent),
                      heightFactor: 1,
                      child: Container(color: AppColors.lightGreen),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              // A fixed column, so every row's track has the same length
              // and the bars compare by eye.
              SizedBox(
                width: 48.w,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    percent,
                    key: ValueKey(
                      'income-source-percent-${share.category.name}',
                    ),
                    maxLines: 1,
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
