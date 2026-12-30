import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

/// The period's spending per category: a donut with the total in its
/// middle, and a legend row (colour, name, amount, percent) per category,
/// largest first. The legend sits beside the donut, or under it when large
/// text leaves too little room there.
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
    if (shares.isEmpty) {
      return Text(
        emptyMessage,
        key: const ValueKey('breakdown-empty'),
        style: TextStyle(color: AppColors.muted, fontSize: 14.sp),
      );
    }
    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.2) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [_donut(170.r), SizedBox(height: 20.h), legend],
      );
    }
    return Row(
      children: [_donut(136.r), SizedBox(width: 24.w), Expanded(child: legend)],
    );
  }

  Widget _donut(double size) {
    final total = shares.fold<double>(0, (s, e) => s + e.amount);
    final ring = size * 0.16;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            key: const ValueKey('spending-donut'),
            PieChartData(
              sectionsSpace: shares.length > 1 ? 3.r : 0,
              centerSpaceRadius: size / 2 - ring,
              startDegreeOffset: -90,
              sections: [
                for (final share in shares)
                  PieChartSectionData(
                    value: share.amount,
                    color: share.category.tint.chart,
                    radius: ring,
                    showTitle: false,
                  ),
              ],
            ),
          ),
          // The middle of the donut: the period's total.
          SizedBox(
            width: size * 0.6,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    plainAmount(total),
                    semanticsLabel: formatMoney(total, currency: currency),
                    key: const ValueKey('breakdown-total'),
                    maxLines: 1,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                Text(
                  'spent',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.sp),
                ),
              ],
            ),
          ),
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
    final name = share.category.label;
    final amount = formatMoney(share.amount, currency: currency);
    final percent = formatPercent(share.percent);
    return Semantics(
      label: '$name, $amount, $percent',
      excludeSemantics: true,
      child: Row(
        children: [
          Container(
            width: 10.r,
            height: 10.r,
            decoration: BoxDecoration(
              color: share.category.tint.chart,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    amount,
                    key: ValueKey('category-amount-${share.category.name}'),
                    maxLines: 1,
                    style: TextStyle(color: AppColors.muted, fontSize: 12.sp),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Text(
            percent,
            key: ValueKey('category-percent-${share.category.name}'),
            maxLines: 1,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 14.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
