import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

/// One figure of the selected period (largest expense, savings rate...)
/// with what it was in the period compared with and the change between
/// them. The screen formats [value] and [previous] (money via
/// `formatMoney`).
class MonthlyRateCard extends StatelessWidget {
  final String title;

  /// An `AppAssets` SVG path.
  final String icon;

  /// The figure, already formatted; `null` shows a small "–".
  final String? value;

  /// Defaults to white; the savings rate passes `lightGreen`.
  final Color? valueColor;

  /// e.g. "Food · 12 Oct 2026"; hidden when null.
  final String? detail;

  /// The figure in the period compared with, already formatted; `null`
  /// when it had none.
  final String? previous;

  final double? change;
  final bool higherIsBetter;

  /// The change is shown without a good/bad colour.
  final bool neutral;

  /// [change] is in percentage points, not percent.
  final bool points;

  final Comparison against;

  /// What [previous] lacks when it is null: "No expenses in the previous
  /// month".
  final String what;

  const MonthlyRateCard({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.against,
    required this.what,
    this.valueColor,
    this.detail,
    this.previous,
    this.change,
    this.higherIsBetter = true,
    this.neutral = false,
    this.points = false,
  });

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return StatsCard(
      padding: EdgeInsets.all(15.r),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 30.r,
                width: 30.r,
                padding: EdgeInsets.all(8.r),
                decoration: BoxDecoration(
                  color: AppColors.lightGreen.withValues(alpha: 0.19),
                  border: Border.all(
                    color: AppColors.lightGreen.withValues(alpha: 0.25),
                  ),
                  shape: BoxShape.circle,
                ),
                child: SvgPicture.asset(
                  icon,
                  colorFilter: const ColorFilter.mode(
                    AppColors.lightGreen,
                    BlendMode.srcIn,
                  ),
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value ?? '–',
              key: const ValueKey('rate-value'),
              maxLines: 1,
              style:
                  value == null
                      ? TextStyle(
                        color: AppColors.offWhite,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w500,
                      )
                      : TextStyle(
                        color: valueColor ?? AppColors.white,
                        fontSize: 24.sp,
                        fontWeight: FontWeight.w600,
                      ),
            ),
          ),
          if (detail != null) ...[
            SizedBox(height: 2.h),
            Text(
              detail!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.offWhite, fontSize: 12.sp),
            ),
          ],
          SizedBox(height: 10.h),
          Text(
            previous == null
                ? 'No $what ${against.inText}'
                : '${against.heading}: $previous',
            key: const ValueKey('rate-previous'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.white,
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          // Without a change (nothing this period) the row would only
          // repeat that there is nothing to compare.
          if (previous != null && change != null) ...[
            SizedBox(height: 4.h),
            ChangeText(
              key: const ValueKey('rate-change'),
              change: change,
              against: against,
              higherIsBetter: higherIsBetter,
              neutral: neutral,
              points: points,
            ),
          ],
        ],
      ),
    );
  }
}
