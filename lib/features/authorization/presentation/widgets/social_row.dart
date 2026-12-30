import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/config/features.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// "Or [label]" plus the Google / Microsoft / Apple buttons. Renders nothing
/// while [AppFeatures.socialLogin] is off.
class SocialRow extends StatelessWidget {
  /// The caption above the buttons, e.g. 'Or sign in with'.
  final String label;

  const SocialRow({super.key, this.label = 'Or continue with'});

  @override
  Widget build(BuildContext context) {
    if (!AppFeatures.socialLogin) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: 30.h),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.offWhite, fontSize: 14.sp),
          ),
          SizedBox(height: 30.h),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _SocialButton(AppAssets.google),
              _SocialButton(AppAssets.microsoft),
              _SocialButton(AppAssets.apple),
            ],
          ),
        ],
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  final String asset;

  const _SocialButton(this.asset);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 65.r,
      width: 65.r,
      padding: EdgeInsets.all(15.r),
      decoration: BoxDecoration(
        color: AppColors.lightGreen.withValues(alpha: 0.25),
        shape: BoxShape.circle,
      ),
      child: SvgPicture.asset(
        asset,
        colorFilter: const ColorFilter.mode(AppColors.white, BlendMode.srcIn),
        height: 25.r,
        width: 25.r,
      ),
    );
  }
}
