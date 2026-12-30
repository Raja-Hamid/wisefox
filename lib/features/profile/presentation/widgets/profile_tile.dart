import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// A row of the Profile and Settings lists: [icon] in a tinted circle (or a
/// [leading] widget of the same size), the [title], and on the right an
/// optional [value], [trailing] widget or chevron.
///
/// It is announced as one button, or as plain text without [onTap].
class ProfileTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final String? value;
  final Widget? trailing;

  /// Shows a chevron: the row opens another screen.
  final bool chevron;

  /// Red: the row leads to deleting something for good.
  final bool danger;
  final VoidCallback? onTap;

  const ProfileTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.value,
    this.trailing,
    this.chevron = false,
    this.danger = false,
    this.onTap,
  }) : assert((icon == null) != (leading == null));

  /// Diameter of the leading circle.
  static double get leadingSize => 40.r;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: EdgeInsets.symmetric(vertical: 9.h),
      child: Row(
        children: [
          leading ??
              IconCircle(
                size: leadingSize,
                background:
                    danger ? AppColors.dangerSoft : AppColors.tintIndigo,
                child: Icon(
                  icon,
                  size: 20.r,
                  color: danger ? AppColors.danger : AppColors.indigo,
                ),
              ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: danger ? AppColors.danger : AppColors.ink,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: EdgeInsets.only(top: 1.h),
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.muted, fontSize: 13.sp),
                    ),
                  ),
              ],
            ),
          ),
          if (value != null) ...[
            SizedBox(width: 12.w),
            Expanded(
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(color: AppColors.muted, fontSize: 14.sp),
              ),
            ),
          ],
          if (trailing != null) ...[SizedBox(width: 12.w), trailing!],
          if (chevron) ...[
            SizedBox(width: 12.w),
            Icon(
              CupertinoIcons.chevron_forward,
              size: 16.r,
              color: AppColors.muted,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return MergeSemantics(child: row);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(kMinInteractiveDimensionCupertino),
      onPressed: onTap,
      child: row,
    );
  }
}
