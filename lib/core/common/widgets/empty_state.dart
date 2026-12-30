import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// A centered placeholder for an empty list: an icon (an SVG [asset] or a
/// [icon] glyph), a [title], an optional [message] and an optional action.
///
/// The action is either a custom [action] widget or, for the common case,
/// a text button built from [actionLabel] and [onAction].
class EmptyState extends StatelessWidget {
  final IconData? icon;
  final String? asset;
  final String title;
  final String? message;
  final Widget? action;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? color;

  const EmptyState({
    super.key,
    required this.title,
    this.icon,
    this.asset,
    this.message,
    this.action,
    this.actionLabel,
    this.onAction,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppColors.darkGrey;
    final Widget? glyph =
        asset != null
            ? SvgPicture.asset(
              asset!,
              width: 48.r,
              height: 48.r,
              colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
            )
            : icon != null
            ? Icon(icon, size: 48.r, color: tint)
            : null;
    final Widget? actionWidget =
        action ??
        (actionLabel != null && onAction != null
            ? CupertinoButton(
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  color: AppColors.linkPurple,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
            : null);

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (glyph != null) ...[glyph, SizedBox(height: 12.h)],
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color ?? AppColors.black,
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (message != null) ...[
              SizedBox(height: 6.h),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: tint, fontSize: 13.sp),
              ),
            ],
            if (actionWidget != null) ...[SizedBox(height: 8.h), actionWidget],
          ],
        ),
      ),
    );
  }
}
