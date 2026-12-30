import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

/// The period's income total and its top [shown] sources, each with a
/// share bar, plus "+N more, Rs. 20,000 (1.6%)" for the other sources
/// together, so the rows always account for the whole total.
class IncomesChart extends StatelessWidget {
  static const int shown = 3;

  /// From `incomeBySource`: largest first, percents adding up to 100.
  final List<CategoryShare<IncomeType>> shares;
  final String currency;

  /// Shown after the total, e.g. "earned in October 2026".
  final String title;

  /// Shown instead of the rows when [shares] is empty.
  final String emptyMessage;

  const IncomesChart({
    super.key,
    required this.shares,
    required this.currency,
    this.title = 'earned',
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TotalLine(
          total: formatMoney(total, currency: currency),
          totalKey: const ValueKey('incomes-total'),
          caption: top.isEmpty ? emptyMessage : title,
          sentence: top.isEmpty,
          captionKey: top.isEmpty ? const ValueKey('incomes-empty') : null,
        ),
        for (final share in top)
          Padding(
            padding: EdgeInsets.only(top: 16.h),
            child: SourceShareRow(
              key: ValueKey('income-source-${share.category.name}'),
              share: share,
              currency: currency,
            ),
          ),
        if (rest.count > 0)
          Padding(
            // Lines up with the source names.
            padding: EdgeInsets.only(top: 14.h, left: 44.r + 14.w),
            child: Text(
              '+${rest.count} more, '
              '${formatMoney(rest.amount, currency: currency)} '
              '(${formatPercent(rest.percent)})',
              key: const ValueKey('incomes-more'),
              style: TextStyle(color: AppColors.muted, fontSize: 13.sp),
            ),
          ),
      ],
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
    final tint = share.category.tint;
    final amount = formatMoney(share.amount, currency: currency);
    return Semantics(
      label: '$name, $amount, $percent',
      excludeSemantics: true,
      child: Row(
        children: [
          IconCircle(
            background: tint.background,
            child: share.category.categoryIcon.build(
              size: 22.r,
              color: tint.foreground,
            ),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NameAndAmount(
                  name: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  amount: Text(
                    amount,
                    maxLines: 1,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(height: 4.h),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30.r),
                        child: Container(
                          height: 8.h,
                          color: AppColors.track,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            key: ValueKey(
                              'income-source-bar-${share.category.name}',
                            ),
                            widthFactor: fillOf(share.percent),
                            heightFactor: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: tint.chart,
                                borderRadius: BorderRadius.circular(30.r),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    // A fixed column, so every row's track has the same
                    // length and the bars compare by eye.
                    SizedBox(
                      width: MediaQuery.textScalerOf(context).scale(44.w),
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
                            color: AppColors.muted,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
