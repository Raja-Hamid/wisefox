import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// An inline load error: a warning icon, the [message] and a Retry button
/// that calls [onRetry]. Use it in place of a blocking error dialog for
/// failed fetches.
class ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final String retryLabel;
  final Color? color;

  const ErrorRetry({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = 'Retry',
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.exclamationmark_circle,
              size: 40.r,
              color: CupertinoColors.systemRed,
            ),
            SizedBox(height: 10.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color ?? AppColors.black,
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: 12.h),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20.r),
                gradient: const LinearGradient(
                  colors: AppColors.roundedButtonGradient,
                ),
              ),
              child: CupertinoButton(
                padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 8.h),
                minimumSize: const Size.square(
                  kMinInteractiveDimensionCupertino,
                ),
                onPressed: onRetry,
                child: Text(
                  retryLabel,
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
