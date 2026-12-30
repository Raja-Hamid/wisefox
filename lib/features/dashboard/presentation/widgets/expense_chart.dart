import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

/// "Week", "Month" or "Year".
String periodKindLabel(StatsPeriodKind kind) {
  switch (kind) {
    case StatsPeriodKind.week:
      return 'Week';
    case StatsPeriodKind.month:
      return 'Month';
    case StatsPeriodKind.year:
      return 'Year';
  }
}

/// A bar per [ChartBucket] with its label underneath, under a headline of
/// the buckets' total. The period is picked outside the chart (the
/// Statistics segmented control), so the chart has no picker of its own.
/// Pressing any slot, an empty one included, shows "label · amount".
///
/// The bars are drawn by fl_chart (on a canvas), so tests read them from
/// the [BarChart]'s data: one group per bucket, `toY` = the bucket amount.
class ExpenseChart extends StatelessWidget {
  final List<ChartBucket> buckets;
  final String currency;

  /// Shown above the total, e.g. "Spent this month" or "Last 7 days".
  final String title;

  /// The bar drawn in green (today, or the current week or month).
  final int? highlightIndex;

  /// Shown under the total when every bucket is empty, e.g. "No spending
  /// this week".
  final String? emptyCaption;

  /// Height of the bar area (labels included).
  final double? chartHeight;

  const ExpenseChart({
    super.key,
    required this.buckets,
    required this.currency,
    required this.title,
    this.highlightIndex,
    this.emptyCaption,
    this.chartHeight,
  });

  /// The y-axis top: a little above the tallest bar, or 1 when every bucket
  /// is empty (fl_chart needs a non-zero range).
  static double maxYOf(List<ChartBucket> buckets) {
    final tallest = buckets.fold<double>(0, (m, b) => math.max(m, b.amount));
    return tallest <= 0 ? 1 : tallest * 1.15;
  }

  @override
  Widget build(BuildContext context) {
    final total = buckets.fold<double>(0, (s, b) => s + b.amount);
    return StatsCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.offWhite, fontSize: 12.sp),
          ),
          SizedBox(height: 2.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(total, currency: currency),
              key: const ValueKey('expense-chart-total'),
              maxLines: 1,
              style: TextStyle(
                color: AppColors.white,
                fontSize: 22.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (total == 0 && emptyCaption != null) ...[
            SizedBox(height: 2.h),
            Text(
              emptyCaption!,
              key: const ValueKey('expense-chart-empty'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.offWhite, fontSize: 12.sp),
            ),
          ],
          SizedBox(height: 16.h),
          SizedBox(
            height: chartHeight ?? 160.h,
            child: Semantics(
              label: [
                for (final b in buckets)
                  '${b.label} ${formatMoney(b.amount, currency: currency)}',
              ].join(', '),
              excludeSemantics: true,
              child: LayoutBuilder(
                builder: (context, constraints) => _bars(constraints.maxWidth),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bars(double width) {
    final count = math.max(buckets.length, 1);
    final slot = width / count;
    final barWidth = (slot * 0.5).clamp(4.w, 22.w);
    final labelHeight = 22.h;
    final maxY = maxYOf(buckets);
    return BarChart(
      key: const ValueKey('expense-chart'),
      BarChartData(
        maxY: maxY,
        minY: 0,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine:
              (_) => FlLine(
                color: AppColors.white.withValues(alpha: 0.2),
                strokeWidth: 1,
              ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: labelHeight,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= buckets.length) return const SizedBox();
                return SideTitleWidget(
                  meta: meta,
                  space: 6.h,
                  // Each label gets its bar's slot and shrinks to fit it, so
                  // twelve month names never collide.
                  child: SizedBox(
                    width: slot,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        buckets[i].label,
                        key: ValueKey('chart-label-$i'),
                        maxLines: 1,
                        style: TextStyle(
                          color:
                              i == highlightIndex
                                  ? AppColors.lightGreen
                                  : AppColors.white,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          // A touch anywhere in a bar's slot counts, its empty track
          // included, so a Rs. 0 bar still shows its tooltip.
          allowTouchBarBackDraw: true,
          touchExtraThreshold: EdgeInsets.symmetric(
            horizontal: math.max(0, (slot - barWidth) / 2),
            vertical: 4.h,
          ),
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.white,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItem:
                (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                  '${buckets[groupIndex].label}\n'
                  '${formatMoney(buckets[groupIndex].amount, currency: currency)}',
                  TextStyle(
                    color: AppColors.darkBlue,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < buckets.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: buckets[i].amount,
                  width: barWidth,
                  color:
                      i == highlightIndex
                          ? AppColors.lightGreen
                          : AppColors.white,
                  // Rounded on top only, and only slightly: fl_chart never
                  // draws a rod shorter than its corners, so a full pill
                  // radius would make small amounts look as tall as the
                  // bar is wide.
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(math.min(barWidth / 2, 4.r)),
                  ),
                  backDrawRodData: BackgroundBarChartRodData(
                    show: true,
                    toY: maxY,
                    color: AppColors.white.withValues(alpha: 0.08),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
