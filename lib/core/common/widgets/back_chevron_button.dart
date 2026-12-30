import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// The white back chevron used on the gradient screens (auth, profile).
///
/// It is announced as "Back" to screen readers. [onPressed] defaults to
/// `Navigator.maybePop`, which behaves like the system back gesture.
class BackChevronButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final EdgeInsetsGeometry padding;
  final Color? color;

  const BackChevronButton({
    super.key,
    this.onPressed,
    this.padding = EdgeInsets.zero,
    this.color,
  });

  static const String semanticLabel = 'Back';

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: padding,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      child: Icon(
        CupertinoIcons.back,
        size: 28.sp,
        color: color ?? AppColors.white,
        semanticLabel: semanticLabel,
      ),
    );
  }
}
