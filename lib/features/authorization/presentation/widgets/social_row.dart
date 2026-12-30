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
      padding: EdgeInsets.only(top: 24.h),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.muted, fontSize: 14.sp),
          ),
          SizedBox(height: 14.h),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SocialButton(AppAssets.google),
              SizedBox(width: 16),
              _SocialButton(AppAssets.microsoft),
              SizedBox(width: 16),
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
      height: 56.r,
      width: 56.r,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.line),
      ),
      child: SvgPicture.asset(
        asset,
        colorFilter: const ColorFilter.mode(AppColors.ink, BlendMode.srcIn),
        height: 22.r,
        width: 22.r,
      ),
    );
  }
}
