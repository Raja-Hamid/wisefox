import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';

/// A share such as `33.3%` or `50%` (one decimal, dropped when it is 0).
String formatPercent(double percent) {
  final rounded = (percent * 10).round() / 10;
  return rounded == rounded.roundToDouble()
      ? '${rounded.toStringAsFixed(0)}%'
      : '${rounded.toStringAsFixed(1)}%';
}

/// "+12.5%", "-3%", or with [points] "+5 pts". `null` reads as "–". From
/// 1000 up the figure says nothing more, so it prints as ">+999%" (or
/// "<-999 pts").
String formatChange(double? change, {bool points = false}) {
  if (change == null || change.isNaN || change.isInfinite) return '–';
  final unit = points ? ' pts' : '%';
  if (change >= 999.95) return '>+999$unit';
  if (change <= -999.95) return '<-999$unit';
  final rounded = (change * 10).round() / 10;
  if (rounded == 0) return '0$unit';
  final text =
      rounded == rounded.roundToDouble()
          ? rounded.abs().toStringAsFixed(0)
          : rounded.abs().toStringAsFixed(1);
  final sign = rounded > 0 ? '+' : '-';
  return '$sign$text$unit';
}

/// "week", "month" or "year".
String periodNoun(StatsPeriodKind kind) {
  switch (kind) {
    case StatsPeriodKind.week:
      return 'week';
    case StatsPeriodKind.month:
      return 'month';
    case StatsPeriodKind.year:
      return 'year';
  }
}

/// What a summary's changes are measured against, worded for the figures:
/// the whole previous period ("vs previous month", "in the previous
/// month", "Previous month: ..."), or, while the period is still running,
/// the same days of it ("vs 1 - 18 Sep 2026", "for 1 - 18 Sep 2026",
/// "1 - 18 Sep 2026: ...").
class Comparison {
  /// "previous month" or "1 - 18 Sep 2026".
  final String label;

  /// Whether [label] is a range of days rather than "previous month".
  final bool isRange;

  const Comparison({required this.label, this.isRange = false});

  /// The whole previous [kind] period.
  Comparison.previous(StatsPeriodKind kind)
    : label = 'previous ${periodNoun(kind)}',
      isRange = false;

  factory Comparison.of(PeriodSummary summary) => Comparison(
    label: summary.comparedLabel,
    isRange: summary.isPartialComparison,
  );

  /// "vs previous month".
  String get vs => 'vs $label';

  /// "in the previous month" or "for 1 - 18 Sep 2026".
  String get inText => isRange ? 'for $label' : 'in the $label';

  /// "Previous month" or "1 - 18 Sep 2026", to put before a value.
  String get heading =>
      isRange ? label : '${label[0].toUpperCase()}${label.substring(1)}';
}

/// A change against the previous period: a triangle and its size, e.g.
/// "▲ 12.5%". What it is measured against is stated once next to the figures,
/// so screen readers get the whole sentence here: "Up 12.5% vs previous
/// month", or with no change to show, "No [what] in the previous month to
/// compare with" (a dash on screen).
///
/// Green when the change goes the good way ([higherIsBetter]), red when it
/// doesn't, plain when there is nothing to compare with, no change, or the
/// direction is neither good nor bad ([neutral]). [format] prints the
/// change's size (never negative) instead of [formatChange]; the net shows
/// an amount.
class ChangeText extends StatelessWidget {
  final double? change;
  final Comparison against;
  final bool higherIsBetter;
  final bool neutral;
  final bool points;
  final String Function(double size)? format;

  /// "income" or "spending"; `null` reads as "Nothing".
  final String? what;

  /// Uses the colours for the night sky instead of those for the snow.
  final bool onSky;

  const ChangeText({
    super.key,
    required this.change,
    required this.against,
    this.higherIsBetter = true,
    this.neutral = false,
    this.points = false,
    this.format,
    this.what,
    this.onSky = false,
  });

  static TextStyle get textStyle =>
      TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600);

  /// The size of [change] as printed after the triangle, or a dash.
  static String sizeLabel(
    double? change, {
    bool points = false,
    String Function(double size)? format,
  }) {
    if (change == null) return '–';
    final size = change.abs();
    return format?.call(size) ??
        // The triangle already says which way it went.
        formatChange(size, points: points).replaceFirst('+', '');
  }

  @override
  Widget build(BuildContext context) {
    final value = change;
    final text = sizeLabel(value, points: points, format: format);
    final unchanged =
        value != null &&
        (format == null
            ? text == '0%' || text == '0 pts'
            : value.abs() < 0.005);
    final moved = value != null && !unchanged;
    final up = moved && value > 0;
    final Color color;
    if (!moved || neutral) {
      color = onSky ? AppColors.haze : AppColors.muted;
    } else if (up == higherIsBetter) {
      color = onSky ? AppColors.auroraGreen : AppColors.incomeText;
    } else {
      color = onSky ? AppColors.dangerOnSky : AppColors.danger;
    }
    return Semantics(
      label:
          value == null
              ? '${what == null ? 'Nothing' : 'No $what'} ${against.inText} '
                  'to compare with'
              : unchanged
              ? 'No change ${against.vs}'
              : '${up ? 'Up' : 'Down'} $text ${against.vs}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (moved) ...[
              Icon(
                up
                    ? CupertinoIcons.arrowtriangle_up_fill
                    : CupertinoIcons.arrowtriangle_down_fill,
                size: 9.sp,
                color: color,
                applyTextScaling: true,
              ),
              SizedBox(width: 4.w),
            ],
            Text(text, maxLines: 1, style: textStyle.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}

/// A [name] that takes the room left by an [amount] at its natural width.
/// The amount shrinks (never wraps) only past [maxAmountFraction] of the
/// row, so a long figure can't push the name out, and a short one leaves
/// the name all the rest instead of half the row.
class NameAndAmount extends StatelessWidget {
  final Widget name;
  final Widget amount;
  final double maxAmountFraction;

  const NameAndAmount({
    super.key,
    required this.name,
    required this.amount,
    this.maxAmountFraction = 0.6,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          children: [
            Expanded(child: name),
            SizedBox(width: 8.w),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * maxAmountFraction,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: amount,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A section's total with what it is after it: "Rs. 60,370 spent in
/// December 2026". The [caption] moves to its own line when they don't fit,
/// and always when it is a sentence of its own ([sentence]: "No spending in
/// December 2026").
class TotalLine extends StatelessWidget {
  final String total;
  final Key totalKey;
  final String caption;
  final Key? captionKey;
  final bool sentence;

  const TotalLine({
    super.key,
    required this.total,
    required this.totalKey,
    required this.caption,
    this.captionKey,
    this.sentence = false,
  });

  @override
  Widget build(BuildContext context) {
    final children = [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          total,
          key: totalKey,
          maxLines: 1,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 15.sp,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      Text(
        caption,
        key: captionKey,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: AppColors.muted, fontSize: 14.sp),
      ),
    ];
    if (sentence) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }
    return Wrap(
      spacing: 6.w,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }
}
