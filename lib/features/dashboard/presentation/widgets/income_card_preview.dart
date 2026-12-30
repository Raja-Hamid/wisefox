import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/card_title.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';

/// A small card in Home's income carousel: category icon and title, the
/// already formatted [amount] and a relative [time] ("2 days ago").
class IncomeCardPreview extends StatelessWidget {
  final String title;
  final CategoryIcon icon;
  final String amount;
  final String time;
  final double height;
  final double width;

  const IncomeCardPreview({
    super.key,
    required this.title,
    required this.icon,
    required this.amount,
    required this.time,
    required this.height,
    required this.width,
  });

  static const Color _green = AppColors.mediumGreen;
  static const Color _lightGreen = AppColors.lightGreen;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$title, $amount, $time',
      excludeSemantics: true,
      child: Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              offset: const Offset(7, 7),
              blurRadius: 10.r,
              spreadRadius: 0,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20.r),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30.0, sigmaY: 30.0),
            child: Container(
              padding: EdgeInsets.all(16.r),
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
                        height: 25.r,
                        width: 25.r,
                        padding: EdgeInsets.all(5.r),
                        decoration: BoxDecoration(
                          color: _lightGreen.withValues(alpha: 0.50),
                          border: Border.all(
                            color: _green.withValues(alpha: 0.20),
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: icon.build(size: 15.r, color: _green),
                      ),
                      SizedBox(width: 5.w),
                      Expanded(
                        child: CardTitle(
                          title,
                          style: TextStyle(
                            color: AppColors.black,
                            fontSize: 14.sp,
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
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    time,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.darkGrey,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
