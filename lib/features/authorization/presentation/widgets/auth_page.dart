import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/aurora_sky.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// The layout every signed-out form shares: a centred [title] and [subtitle]
/// on the night sky, the fox sitting on the snow under them, and [children]
/// (the form) on the snow below.
///
/// The form is laid out in full, not lazily, so every field is validated
/// even when it is scrolled out of view.
class AuthPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  /// Shows Back on the sky; it acts like the system back gesture.
  final bool showBack;

  /// A lower sky with a small fox to the right, for forms with many fields.
  final bool compact;

  const AuthPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = true,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final foxWidth = compact ? 66.r : 112.r;
    final foxX = compact ? .82 : .51;
    // How far the fox reaches above the header's bottom edge, given how
    // AuroraSky seats it, so the text above always clears its ears.
    final foxReach =
        foxWidth * 101 / 88 - AuroraPainter.snowOffset(foxX, 40.h) - 4.h;
    return AuroraPage(
      fox: true,
      foxWidth: foxWidth,
      foxX: foxX,
      headerPadding: EdgeInsets.fromLTRB(
        24.w,
        // Without Back its room is kept, so the titles line up.
        insets.top + 4.h + (showBack ? 0 : kMinInteractiveDimensionCupertino),
        24.w,
        math.max(0, foxReach) + (compact ? 14.h : 64.h),
      ),
      titleBar:
          showBack
              ? const Align(
                alignment: Alignment.centerLeft,
                child: BackChevronButton(),
              )
              : null,
      header: Column(
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.white,
                fontSize: 33.sp,
                height: 1.2,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              // White, not haze: the text crosses the light ribbon, where haze
              // falls just short of 4.5:1.
              color: AppColors.white,
              fontSize: 15.sp,
              height: 1.4,
            ),
          ),
        ],
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            24.w,
            compact ? 20.h : 32.h,
            24.w,
            insets.bottom + 20.h,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
  }
}

/// "New here? Create an account": a [question] and the [action] that answers
/// it, tappable as one line.
class AuthSwitchLink extends StatelessWidget {
  final String question;
  final String action;
  final VoidCallback onPressed;

  const AuthSwitchLink({
    super.key,
    required this.question,
    required this.action,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CupertinoButton(
        padding: EdgeInsets.symmetric(horizontal: 8.w),
        minimumSize: const Size.square(kMinInteractiveDimensionCupertino),
        onPressed: onPressed,
        child: Text.rich(
          TextSpan(
            text: '$question ',
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w400,
            ),
            children: [
              TextSpan(
                text: action,
                style: const TextStyle(
                  color: AppColors.link,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14.sp, height: 1.4),
        ),
      ),
    );
  }
}
