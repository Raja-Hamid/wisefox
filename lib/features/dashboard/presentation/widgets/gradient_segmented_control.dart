import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

class GradientSegmentedControl extends StatelessWidget {
  final String selectedSegment;
  final ValueChanged<String?> onValueChanged;

  const GradientSegmentedControl({
    super.key,
    required this.selectedSegment,
    required this.onValueChanged,
  });

  @override
  Widget build(BuildContext context) {
    // No fixed height: each segment is at least 44 px tall (the minimum
    // tap target), so the bar keeps that on short screens too.
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(5.r),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.segmentDark, AppColors.segmentLight],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(15.r),
      ),
      child: CupertinoSlidingSegmentedControl(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
        thumbColor: AppColors.lightGreyish,
        backgroundColor: Colors.transparent,
        groupValue: selectedSegment,
        onValueChanged: onValueChanged,
        children: <String, Widget>{
          'Income': Container(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimensionCupertino,
            ),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: 10.r),
            child: Text(
              'Income',
              style: TextStyle(
                color:
                    selectedSegment == 'Income'
                        ? AppColors.darkBlue
                        : AppColors.white,
                fontSize: 15.sp,
              ),
            ),
          ),
          'Spendings': Container(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimensionCupertino,
            ),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: 10.r),
            child: Text(
              'Spendings',
              style: TextStyle(
                color:
                    selectedSegment == 'Spendings'
                        ? AppColors.darkBlue
                        : AppColors.white,
                fontSize: 15.sp,
              ),
            ),
          ),
        },
      ),
    );
  }
}
