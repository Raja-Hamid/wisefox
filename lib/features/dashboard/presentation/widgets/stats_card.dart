import 'package:flutter/cupertino.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';

/// The blue gradient card behind every chart and rate on the Statistics tab
/// (and Home's spending chart). It sizes to its content, so a wider font
/// grows the card instead of overflowing it.
class StatsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const StatsCard({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20.r),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0165DD).withValues(alpha: 0.89),
            const Color(0xFF013677).withValues(alpha: 0.93),
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Red for a change in the wrong direction (more spending, less income).
Color get statsBadColor => const Color(0xffFF9C9C);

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

/// What a summary's changes are measured against, worded for the cards:
/// the whole previous period ("vs previous month", "in the previous
/// month", "Previous month: ..."), or, while the period is still running,
/// the same days of it ("vs 1 - 18 Sep 2026", "in 1 - 18 Sep 2026",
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

  /// "in the previous month" or "in 1 - 18 Sep 2026".
  String get inText => isRange ? 'in $label' : 'in the $label';

  /// "Previous month" or "1 - 18 Sep 2026", to put before a value.
  String get heading =>
      isRange ? label : '${label[0].toUpperCase()}${label.substring(1)}';
}

/// A change against the previous period, e.g. "▲ +12.5% vs previous month".
/// Green when the change goes the good way ([higherIsBetter]), red when it
/// doesn't, white when there is nothing to compare with, no change, or the
/// direction is neither good nor bad ([neutral]). [format] prints the change
/// instead of [formatChange] (the Overview's net shows an amount).
/// With no change it says what was missing: "No [what] in the previous
/// month to compare with".
class ChangeText extends StatelessWidget {
  final double? change;
  final Comparison against;
  final bool higherIsBetter;
  final bool neutral;
  final bool points;
  final String Function(double change)? format;

  /// "income" or "spending"; `null` reads as "Nothing".
  final String? what;

  const ChangeText({
    super.key,
    required this.change,
    required this.against,
    this.higherIsBetter = true,
    this.neutral = false,
    this.points = false,
    this.format,
    this.what,
  });

  @override
  Widget build(BuildContext context) {
    final value = change;
    final String text;
    final Color color;
    if (value == null) {
      text =
          '${what == null ? 'Nothing' : 'No $what'} ${against.inText} '
          'to compare with';
      color = AppColors.offWhite;
    } else {
      final printed =
          format?.call(value) ?? formatChange(value, points: points);
      final unchanged =
          format == null
              ? printed == '0%' || printed == '0 pts'
              : value.abs() < 0.005;
      if (unchanged) {
        text = '$printed ${against.vs}';
        color = AppColors.offWhite;
      } else {
        final good = (value > 0) == higherIsBetter;
        text = '${value > 0 ? '▲' : '▼'} $printed ${against.vs}';
        color =
            neutral
                ? AppColors.offWhite
                : good
                ? AppColors.lightGreen
                : statsBadColor;
      }
    }
    return Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color,
        fontSize: 11.sp,
        fontWeight: FontWeight.w600,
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
