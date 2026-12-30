import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

/// One figure of the selected period (largest expense, savings rate...)
/// as a row, with what it was in the period compared with and the change
/// between them. The screen formats [value] and [previous] (money via
/// `formatMoney`).
class MonthlyRateCard extends StatelessWidget {
  final String title;

  /// An `AppAssets` SVG path.
  final String icon;

  /// The figure, already formatted; `null` shows a small "–".
  final String? value;

  /// Defaults to ink; the savings rate passes a green or red.
  final Color? valueColor;

  /// The colours of the icon and its circle.
  final CategoryTint tint;

  /// e.g. "Food, 12 Oct 2026"; hidden when null.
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
    this.tint = CategoryTint.indigo,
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
    final muted = TextStyle(color: AppColors.muted, fontSize: 13.sp);
    // Large text gets a line for each part, and room to wrap.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.2;
    final was = Text(
      previous == null
          ? 'No $what ${against.inText}'
          : '${against.heading}: $previous',
      key: const ValueKey('rate-previous'),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: muted,
    );
    // Without a change (nothing this period) it would only repeat that there
    // is nothing to compare.
    final delta =
        previous == null || change == null
            ? null
            : ChangeText(
              key: const ValueKey('rate-change'),
              change: change,
              against: against,
              higherIsBetter: higherIsBetter,
              neutral: neutral,
              points: points,
            );
    return MergeSemantics(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconCircle(
              background: tint.background,
              child: SvgPicture.asset(
                icon,
                width: 18.r,
                height: 18.r,
                excludeFromSemantics: true,
                colorFilter: ColorFilter.mode(tint.foreground, BlendMode.srcIn),
              ),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NameAndAmount(
                    maxAmountFraction: 0.5,
                    name: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    amount: Text(
                      value ?? '–',
                      key: const ValueKey('rate-value'),
                      maxLines: 1,
                      style: TextStyle(
                        color:
                            value == null
                                ? AppColors.muted
                                : valueColor ?? AppColors.ink,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(height: 2.h),
                  if (detail != null) ...[
                    Text(
                      detail!,
                      maxLines: large ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                    SizedBox(height: 2.h),
                  ],
                  if (large) ...[
                    was,
                    if (delta != null) ...[SizedBox(height: 2.h), delta],
                  ] else
                    Row(
                      children: [
                        Expanded(child: was),
                        if (delta != null) ...[SizedBox(width: 8.w), delta],
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
