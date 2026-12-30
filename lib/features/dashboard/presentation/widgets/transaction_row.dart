import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';

/// [amount] as [formatMoney] writes it, without the currency symbol: the
/// period's total above the list already shows it.
String _plain(double amount, String currency, {bool signed = false}) {
  final code = currency.toUpperCase();
  return formatMoney(
    amount,
    currency: code,
    signed: signed,
  ).replaceFirst(currencySymbols[code] ?? '$code ', '');
}

/// One income or spending on the Transactions tab. It shows the description
/// over the category, or just the category when there is no description, and
/// the signed amount.
class TransactionRow extends StatelessWidget {
  final String category;
  final CategoryIcon icon;
  final CategoryTint tint;

  /// Always positive; [isIncome] gives it its sign and colour.
  final double amount;
  final bool isIncome;
  final String currency;
  final DateTime date;
  final String? description;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const TransactionRow({
    super.key,
    required this.category,
    required this.icon,
    required this.tint,
    required this.amount,
    required this.isIncome,
    required this.currency,
    required this.date,
    required this.onTap,
    required this.onLongPress,
    this.description,
  });

  @override
  Widget build(BuildContext context) {
    final text = description?.trim() ?? '';
    final signedAmount = isIncome ? amount : -amount;
    return Semantics(
      button: true,
      label: [
        category,
        formatMoney(signedAmount, currency: currency),
        shortDate(date),
        if (text.isNotEmpty) text,
      ].join(', '),
      // The child's semantics are excluded, so the gestures are declared
      // here (long-press offers Edit and Delete).
      onTap: onTap,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(kMinInteractiveDimensionCupertino),
        borderRadius: BorderRadius.zero,
        pressedOpacity: 0.6,
        onPressed: onTap,
        onLongPress: onLongPress,
        child: MoneyRow(
          leading: IconCircle(
            background: tint.background,
            child: icon.build(size: 22.r, color: tint.foreground),
          ),
          title: text.isNotEmpty ? text : category,
          subtitle: text.isNotEmpty ? category : '',
          amount: _plain(signedAmount, currency, signed: isIncome),
          amountColor: isIncome ? AppColors.incomeText : AppColors.ink,
        ),
      ),
    );
  }
}

/// The heading over one day's rows, with the day's total.
class TransactionDayHeader extends StatelessWidget {
  final String heading;
  final double total;
  final String currency;

  /// The first header sits closer to the snow line.
  final bool isFirst;

  const TransactionDayHeader({
    super.key,
    required this.heading,
    required this.total,
    required this.currency,
    this.isFirst = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: AppColors.muted,
      fontSize: 13.sp,
      fontWeight: FontWeight.w600,
    );
    return Semantics(
      header: true,
      label: '$heading, ${formatMoney(total, currency: currency)}',
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.only(top: isFirst ? 4.h : 14.h, bottom: 2.h),
        child: Row(
          children: [
            Expanded(
              child: Text(
                heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            SizedBox(width: 10.w),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 120.w),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_plain(total, currency), maxLines: 1, style: style),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
