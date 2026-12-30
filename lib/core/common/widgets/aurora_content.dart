import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// A section's title on the snow, with an optional text button.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  const SectionHeader(
    this.title, {
    super.key,
    this.actionLabel,
    this.onAction,
    this.actionKey,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: kMinInteractiveDimensionCupertino,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
          if (actionLabel != null)
            CupertinoButton(
              key: actionKey,
              padding: EdgeInsets.only(left: 12.w),
              minimumSize: const Size.square(kMinInteractiveDimensionCupertino),
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  color: AppColors.link,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The tinted circle behind an icon.
class IconCircle extends StatelessWidget {
  final Color background;
  final Widget child;
  final double? size;

  const IconCircle({
    super.key,
    required this.background,
    required this.child,
    this.size,
  });

  @override
  Widget build(BuildContext context) {
    final diameter = size ?? 44.r;
    return Container(
      width: diameter,
      height: diameter,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: child,
    );
  }
}

/// A list row for money: [leading] (an [IconCircle]), a title, a subtitle and
/// the [amount]. It only lays out; wrap it for taps and semantics.
class MoneyRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final String amount;
  final Color amountColor;
  final Key? amountKey;

  /// Read out instead of [amount], such as with its currency.
  final String? amountSemantics;

  const MoneyRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.amountColor = AppColors.ink,
    this.amountKey,
    this.amountSemantics,
  });

  @override
  Widget build(BuildContext context) {
    // Large text gets a second line, so ordinary names still fit.
    final titleLines = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 2 : 1;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        children: [
          leading,
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: titleLines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.muted, fontSize: 13.sp),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 10.w),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 140.w),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                amount,
                key: amountKey,
                semanticsLabel: amountSemantics,
                maxLines: 1,
                style: TextStyle(
                  color: amountColor,
                  fontSize: 15.sp,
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

/// A figure under its label, for the sky ("In this month", "+Rs. 199,000").
/// The figure shrinks to fit its width.
class SkyFigure extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;
  final Color color;

  /// Read out instead of [value], such as with its currency.
  final String? valueSemantics;

  const SkyFigure({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
    this.color = AppColors.white,
    this.valueSemantics,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.haze, fontSize: 13.sp),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            key: valueKey,
            semanticsLabel: valueSemantics,
            maxLines: 1,
            style: TextStyle(
              color: color,
              fontSize: 18.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// A white card on the snow, for grouped content (goals, settings).
class SnowCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const SnowCard({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: AppColors.indigo.withValues(alpha: .09),
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// A goal's progress in northern-light colours. [value] is clamped to 0-1.
class AuroraProgressBar extends StatelessWidget {
  final double value;

  const AuroraProgressBar({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    final height = 10.h;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: AppColors.track,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.isNaN ? 0 : value.clamp(0, 1).toDouble(),
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: const LinearGradient(
                colors: [
                  AppColors.chartLilac,
                  AppColors.glowTeal,
                  AppColors.chartGreen,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
