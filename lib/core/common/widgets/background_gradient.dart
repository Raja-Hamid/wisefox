import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

class BackgroundGradient extends StatelessWidget {
  final Widget? child;
  const BackgroundGradient({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: double.infinity,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomRight,
          end: Alignment.topLeft,
          colors: [CupertinoColors.transparent, AppColors.gradientPurple],
        ),
      ),
      child: Container(
        height: double.infinity,
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [CupertinoColors.transparent, AppColors.gradientBlue],
          ),
        ),
        child: Container(
          height: double.infinity,
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [CupertinoColors.transparent, AppColors.gradientNavy],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
