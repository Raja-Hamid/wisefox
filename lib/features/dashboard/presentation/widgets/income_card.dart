import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/card_title.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';

/// A grid card on the Transactions tab for one [income]: category icon and
/// name, the formatted amount and the date. Fills the space it is given.
class IncomeCard extends StatelessWidget {
  final IncomeEntity income;
  final String currency;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const IncomeCard({
    super.key,
    required this.income,
    this.currency = 'PKR',
    this.onTap,
    this.onLongPress,
  });

  static const Color _green = AppColors.mediumGreen;
  static const Color _lightGreen = AppColors.lightGreen;

  @override
  Widget build(BuildContext context) {
    final title = income.type.label;
    final amount = formatMoney(income.amount, currency: currency);
    final date = shortDate(income.date);
    final description = income.description?.trim() ?? '';
    return Semantics(
      button: true,
      label: [
        title,
        amount,
        date,
        if (description.isNotEmpty) description,
      ].join(', '),
      // The child's semantics are excluded, so the gestures are declared
      // here (long-press offers Edit and Delete).
      onTap: onTap,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                offset: const Offset(0, 7),
                blurRadius: 10.r,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25.r),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30.0, sigmaY: 30.0),
              child: Container(
                padding: EdgeInsets.all(18.r),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_lightGreen, AppColors.offWhite],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: [0, 0.7],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          height: 30.r,
                          width: 30.r,
                          padding: EdgeInsets.all(5.r),
                          decoration: BoxDecoration(
                            color: _lightGreen.withValues(alpha: 0.50),
                            border: Border.all(
                              color: _green.withValues(alpha: 0.20),
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: income.type.categoryIcon.build(
                            size: 18.r,
                            color: _green,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: CardTitle(
                            title,
                            style: TextStyle(
                              color: AppColors.black,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        amount,
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.lightBlack,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      date,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.darkGrey,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (description.isNotEmpty) ...[
                      SizedBox(height: 4.h),
                      Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.darkGrey,
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
