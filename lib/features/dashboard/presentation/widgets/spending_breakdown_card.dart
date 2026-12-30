import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

/// The donut slice color of each spending category, readable on the blue
/// card.
Color spendingCategoryColor(SpendingCategory category) {
  switch (category) {
    case SpendingCategory.food:
      return AppColors.lightGreen;
    case SpendingCategory.transportation:
      return AppColors.primaryColor2;
    case SpendingCategory.entertainment:
      return AppColors.secondaryColor1;
    case SpendingCategory.shopping:
      return AppColors.secondaryColor2;
    case SpendingCategory.other:
      return AppColors.lightOrange;
  }
}

/// The period's spending per category: a donut with the total in its
/// middle, and a legend row (icon, name, amount, percent) per category,
/// largest first.
class SpendingBreakdownCard extends StatelessWidget {
  /// From `spendingByCategory`: largest first, percents adding up to 100.
  final List<CategoryShare<SpendingCategory>> shares;
  final String currency;

  /// Shown instead of the donut when [shares] is empty.
  final String emptyMessage;

  const SpendingBreakdownCard({
    super.key,
    required this.shares,
    required this.currency,
    this.emptyMessage = 'No spending in this period',
  });

  @override
  Widget build(BuildContext context) {
    final total = shares.fold<double>(0, (s, e) => s + e.amount);
    final size = 150.r;
    return StatsCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Spent per category',
            style: TextStyle(
              color: AppColors.lightGreen,
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 12.h),
          if (shares.isEmpty)
            Text(
              emptyMessage,
              key: const ValueKey('breakdown-empty'),
              style: TextStyle(color: AppColors.offWhite, fontSize: 13.sp),
            )
          else ...[
            Center(
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      key: const ValueKey('spending-donut'),
                      PieChartData(
                        sectionsSpace: shares.length > 1 ? 2.r : 0,
                        centerSpaceRadius: size * 0.32,
                        startDegreeOffset: -90,
                        sections: [
                          for (final share in shares)
                            PieChartSectionData(
                              value: share.amount,
                              color: spendingCategoryColor(share.category),
                              radius: size * 0.16,
                              showTitle: false,
                            ),
                        ],
                      ),
                    ),
                    // The middle of the donut: the period's total.
                    SizedBox(
                      width: size * 0.56,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Total',
                            style: TextStyle(
                              color: AppColors.offWhite,
                              fontSize: 11.sp,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formatMoney(total, currency: currency),
                              key: const ValueKey('breakdown-total'),
                              maxLines: 1,
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 14.h),
            for (var i = 0; i < shares.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 8.h),
                child: _LegendRow(
                  key: ValueKey('category-share-${shares[i].category.name}'),
                  share: shares[i],
                  currency: currency,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  final CategoryShare<SpendingCategory> share;
  final String currency;

  const _LegendRow({super.key, required this.share, required this.currency});

  @override
  Widget build(BuildContext context) {
    final color = spendingCategoryColor(share.category);
    final name = share.category.label;
    final amount = formatMoney(share.amount, currency: currency);
    final percent = formatPercent(share.percent);
    return Semantics(
      label: '$name, $amount, $percent',
      excludeSemantics: true,
      child: Row(
        children: [
          Container(
            width: 30.r,
            height: 30.r,
            padding: EdgeInsets.all(7.r),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              border: Border.all(color: color.withValues(alpha: 0.6)),
              shape: BoxShape.circle,
            ),
            child: share.category.categoryIcon.build(size: 16.r, color: color),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: NameAndAmount(
              name: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              amount: Text(
                amount,
                key: ValueKey('category-amount-${share.category.name}'),
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          SizedBox(width: 10.w),
          SizedBox(
            width: 52.w,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                percent,
                key: ValueKey('category-percent-${share.category.name}'),
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
