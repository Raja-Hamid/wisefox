import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/aurora_sky.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/onboarding/data/onboarding_store.dart';

/// One onboarding page: its text, and where the fox sits on the snow
/// ([foxX], 0 left to 1 right) and how big it is (in design pixels).
typedef OnboardingPage =
    ({String title, String body, double foxX, double foxWidth});

class OnboardingScreens extends StatefulWidget {
  /// Defaults to the registered [OnboardingStore].
  final OnboardingStore? store;

  const OnboardingScreens({super.key, this.store});

  static const List<OnboardingPage> pages = [
    (
      title: 'Know where your\nmoney goes',
      body: 'Add what comes in and what goes out. WiseFox keeps the totals.',
      foxX: .5,
      foxWidth: 164,
    ),
    (
      title: 'See what each\nweek costs you',
      body:
          'Compare your weeks, months and years, and see which categories cost the most.',
      foxX: .73,
      foxWidth: 116,
    ),
    (
      title: 'Save up for\nwhat you want',
      body: 'Set a goal and a deadline, then watch it fill as you add money.',
      foxX: .36,
      foxWidth: 196,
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

  /// Skip and Get started: onboarding never shows again, and Sign In replaces it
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AuroraPage.overlayStyle,
      child: CupertinoPageScaffold(
        backgroundColor: AppColors.snow,
        child: Stack(
          children: [
            Column(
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
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(32.w, 24.h, 32.w, 16.h),
                    child: Column(
                      children: [
                        _PageDots(count: _pages.length, current: _currentPage),
                        SizedBox(height: 24.h),
                        AuroraButton(
                          key: const ValueKey('onboarding-next'),
                          label: isLast ? 'Get started' : 'Next',
                          onPressed: _nextPage,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            // The last page's button does the same, so Skip leaves there.
            if (!isLast)
              Positioned(
                top: MediaQuery.paddingOf(context).top + 10.h,
                right: 12.w,
                child: CupertinoButton(
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  minimumSize: const Size.square(
                    kMinInteractiveDimensionCupertino,
                  ),
                  onPressed: _finish,
                  child: Text(
                    'Skip',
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

/// Where the user is in the pages: a longer dot for the current one.
class _PageDots extends StatelessWidget {
  final int count;
  final int current;

  const _PageDots({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: EdgeInsets.symmetric(horizontal: 4.r),
            width: i == current ? 24.r : 8.r,
            height: 8.r,
            decoration: BoxDecoration(
              color: i == current ? AppColors.indigo : AppColors.barIdle,
              borderRadius: BorderRadius.circular(100),
            ),
          ),
      ],
    );
  }
}

/// The night sky takes whatever height is left above the text. When very
/// large text leaves too little of it, the page scrolls instead of
/// overflowing.
class _OnboardingPageView extends StatelessWidget {
  final OnboardingPage page;

  const _OnboardingPageView(this.page);

  @override
  Widget build(BuildContext context) {
    final foxWidth = page.foxWidth.r;
    return CustomScrollView(
      primary: false,
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            children: [
              Expanded(
                child: AuroraSky(
                  fox: true,
                  foxWidth: foxWidth,
                  foxX: page.foxX,
                  // Room for the fox under the status bar and Skip.
                  child: SizedBox(
                    height:
                        MediaQuery.paddingOf(context).top +
                        kMinInteractiveDimensionCupertino +
                        foxWidth,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(32.w, 16.h, 32.w, 0),
                child: Column(
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        page.title,
                        textAlign: TextAlign.center,
                        // Already large; growing it further would push the
                        // body off a small phone.
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.3),
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 29.sp,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                      ),
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      page.body,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 15.sp,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
