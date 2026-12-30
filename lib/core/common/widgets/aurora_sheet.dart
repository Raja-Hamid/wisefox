import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// Opens [sheet] (usually an [AuroraSheet]) from the bottom, on the root
/// navigator.
Future<T?> showAuroraSheet<T>(BuildContext context, Widget sheet) =>
    showCupertinoModalPopup<T>(
      context: context,
      builder:
          (context) => DefaultTextStyle(
            style: CupertinoTheme.of(context).textTheme.textStyle,
            child: sheet,
          ),
    );

/// The frame of a form sheet: a grab handle, the [title] with Cancel, an
/// optional pinned [header], a scrolling [child] and an optional [footer]
/// pinned under it. A hairline shows where more content is scrolled away.
///
/// The keyboard inset is on the outer padding, so the scroll area ends above
/// the keyboard and a focused field scrolls into view.
class AuroraSheet extends StatefulWidget {
  final String title;

  /// Stays in view above the scrolling part (the amount being typed).
  final Widget? header;
  final Widget child;
  final Widget? footer;
  final Key? scrollKey;

  const AuroraSheet({
    super.key,
    required this.title,
    required this.child,
    this.header,
    this.footer,
    this.scrollKey,
  });

  @override
  State<AuroraSheet> createState() => _AuroraSheetState();
}

class _AuroraSheetState extends State<AuroraSheet> {
  bool _moreAbove = false;
  bool _moreBelow = false;

  void _onMetrics(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    final above = metrics.extentBefore > 1;
    final below = metrics.extentAfter > 1;
    if (above == _moreAbove && below == _moreBelow) return;
    setState(() {
      _moreAbove = above;
      _moreBelow = below;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // Small phones and large text need nearly the whole screen.
    final tight =
        size.height < 700 || MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom =
        keyboard > 0 ? 0.0 : MediaQuery.paddingOf(context).bottom;
    Widget hairline(bool shown) => ColoredBox(
      color: shown ? AppColors.line : AppColors.snow,
      child: const SizedBox(height: 1),
    );
    return ClipRRect(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
      child: Container(
        height: size.height * (tight ? 0.95 : 0.88),
        width: double.infinity,
        color: AppColors.snow,
        padding: EdgeInsets.fromLTRB(24.w, 10.h, 24.w, keyboard),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 5.h,
                decoration: BoxDecoration(
                  color: AppColors.barIdle,
                  borderRadius: BorderRadius.circular(5.r),
                ),
              ),
            ),
            SizedBox(height: 4.h),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
                CupertinoButton(
                  key: const ValueKey('sheet-cancel'),
                  padding: EdgeInsets.only(left: 12.w),
                  minimumSize: const Size.square(
                    kMinInteractiveDimensionCupertino,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppColors.link,
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.header != null)
              // Large text must leave room for the fields.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: widget.header!,
              ),
            hairline(_moreAbove),
            Expanded(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (notification) {
                  if (notification.depth == 0) _onMetrics(notification.metrics);
                  return false;
                },
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: (notification) {
                    if (notification.depth == 0) {
                      _onMetrics(notification.metrics);
                    }
                    return false;
                  },
                  child: SingleChildScrollView(
                    key: widget.scrollKey,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.only(
                      top: 6.h,
                      bottom: widget.footer == null ? safeBottom + 20.h : 4.h,
                    ),
                    child: widget.child,
                  ),
                ),
              ),
            ),
            if (widget.footer != null) ...[
              hairline(_moreBelow),
              Padding(
                padding: EdgeInsets.only(top: 12.h, bottom: safeBottom + 12.h),
                child: widget.footer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
