import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/onboarding/data/onboarding_store.dart';

/// One onboarding page: its illustration and caption.
typedef OnboardingPage = ({String image, String title});

class OnboardingScreens extends StatefulWidget {
  /// Defaults to the registered [OnboardingStore].
  final OnboardingStore? store;

  const OnboardingScreens({super.key, this.store});

  static const List<OnboardingPage> pages = [
    (
      image: AppAssets.wallet,
      title: 'Easily track your daily\nincome and expenses.',
    ),
    (
      image: AppAssets.safebox,
      title: 'Your data is protected with\nbank-level security standards.',
    ),
    (
      image: AppAssets.money,
      title: 'Visualize your spending habits\nand make smarter decisions.',
    ),
  ];

  @override
  State<OnboardingScreens> createState() => _OnboardingScreensState();
}

class _OnboardingScreensState extends State<OnboardingScreens> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _leaving = false;

  static const _pages = OnboardingScreens.pages;

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
      );
    } else {
      _finish();
    }
  }

  /// Skip and Finish: onboarding never shows again, and Sign In replaces it
  /// so there is nothing to swipe back to.
  void _finish() {
    if (_leaving) return;
    _leaving = true;
    unawaited((widget.store ?? di<OnboardingStore>()).markSeen());
    Navigator.of(context).pushReplacement(
      CupertinoPageRoute(builder: (context) => const SignInScreen()),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _pages.length - 1;
    return CupertinoPageScaffold(
      backgroundColor: AppColors.white,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(30.w, 40.h, 30.w, 30.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged:
                      (index) => setState(() => _currentPage = index),
                  itemBuilder:
                      (context, index) => _OnboardingPageView(_pages[index]),
                ),
              ),
              SizedBox(height: 24.h),
              Row(
                children: List.generate(_pages.length, (index) {
                  final active = _currentPage == index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: EdgeInsets.symmetric(horizontal: 4.w),
                    width: active ? 12.r : 8.r,
                    height: active ? 12.r : 8.r,
                    decoration: BoxDecoration(
                      color: active ? AppColors.purple : AppColors.lightPurple,
                      shape: BoxShape.circle,
                    ),
                  );
                }),
              ),
              SizedBox(height: 32.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                    onPressed: _finish,
                    child: Text(
                      'Skip',
                      style: TextStyle(
                        color: AppColors.linkPurple,
                        fontSize: 16.sp,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: isLast ? 'Get started' : 'Next',
                    child: GestureDetector(
                      key: const ValueKey('onboarding-next'),
                      onTap: _nextPage,
                      child: Container(
                        width: 60.r,
                        height: 60.r,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppColors.blue,
                          shape: BoxShape.circle,
                        ),
                        child: SvgPicture.asset(
                          AppAssets.arrowRight,
                          width: 24.r,
                          height: 24.r,
                          colorFilter: const ColorFilter.mode(
                            AppColors.offWhite,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The illustration takes whatever height is left after the caption, capped
/// at the design size, so small phones never overflow.
class _OnboardingPageView extends StatelessWidget {
  final OnboardingPage page;

  const _OnboardingPageView(this.page);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 333.w, maxHeight: 420.h),
              child: Image.asset(page.image, fit: BoxFit.contain),
            ),
          ),
        ),
        SizedBox(height: 16.h),
        Text(
          page.title,
          style: TextStyle(
            color: AppColors.black,
            fontSize: 22.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
