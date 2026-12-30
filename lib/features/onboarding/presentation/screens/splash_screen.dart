import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/aurora_sky.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// Shown while the restored session is unknown. It never navigates: the
/// session gate in `app.dart` replaces it once `SessionBloc` resolves.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  /// The fox's size on the native launch screen (`LaunchImage`), which this
  /// screen follows. Not scaled with ScreenUtil: the fox must stay where it
  /// is when Flutter takes over.
  static const Size foxSize = Size(114, 131);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The sky reaches the bottom here, so Android's buttons are light too.
      value: AuroraPage.overlayStyle.copyWith(
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: CupertinoPageScaffold(
        backgroundColor: AppColors.night,
        child: AuroraSky(
          snowHeight: 0,
          child: SizedBox.expand(
            child: Column(
              children: [
                // Equal space above and below keeps the fox itself, not the
                // fox with its name, in the centre.
                const Spacer(),
                SvgPicture.asset(
                  AppAssets.logo,
                  width: foxSize.width,
                  height: foxSize.height,
                  excludeFromSemantics: true,
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(24.w, 20.h, 24.w, 0),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: Text(
                        'WiseFox',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 34.sp,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
