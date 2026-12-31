import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_sky.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/glass.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// A scrolling page that opens on an [AuroraSky] holding [header], with
/// [slivers] on the snow below. Every main screen uses it.
///
/// It handles what scrolling under a dark header needs: the header clears the
/// status bar by itself (don't wrap the page in a SafeArea), a strip of
/// night glass comes in behind the clock and the [titleBar] once the sky
/// scrolls away, and pulling down shows more sky, not a white gap.
class AuroraPage extends StatefulWidget {
  /// The title row (with Back on a pushed page, and a tab's segmented
  /// control under it): it stays at the top while the page scrolls.
  /// [header] starts below it.
  final Widget? titleBar;

  /// [titleBar]'s height, when it is more than one row.
  final double titleBarHeight;
  final Widget header;
  final List<Widget> slivers;

  /// Adds pull to refresh.
  final Future<void> Function()? onRefresh;
  final bool fox;
  final double? foxWidth;
  final double foxX;
  final EdgeInsetsGeometry? headerPadding;
  final Key? scrollKey;
  final ScrollController? controller;

  /// Floats over the page's bottom right corner (the add button).
  final Widget? floating;
  final bool resizeToAvoidBottomInset;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  const AuroraPage({
    super.key,
    this.titleBar,
    this.titleBarHeight = kMinInteractiveDimensionCupertino,
    this.header = const SizedBox.shrink(),
    required this.slivers,
    this.onRefresh,
    this.fox = false,
    this.foxWidth,
    this.foxX = 0.86,
    this.headerPadding,
    this.scrollKey,
    this.controller,
    this.floating,
    this.resizeToAvoidBottomInset = true,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });

  /// The top of a text field's `scrollPadding`: scrolled into view, the
  /// field brings its label with it. The page itself keeps both clear of the
  /// pinned [titleBar].
  static const double fieldClearance = 40;

  /// Light status bar icons, for the sky. The page also runs behind
  /// Android's navigation bar, whose buttons are dark, for the snow.
  static const SystemUiOverlayStyle overlayStyle = SystemUiOverlayStyle(
    statusBarColor: CupertinoColors.transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: CupertinoColors.transparent,
    systemNavigationBarContrastEnforced: false,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  @override
  State<AuroraPage> createState() => _AuroraPageState();
}

class _AuroraPageState extends State<AuroraPage> {
  final ValueNotifier<double> _offset = ValueNotifier(0);
  final GlobalKey _sky = GlobalKey();

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      final pixels = notification.metrics.pixels;
      // A finished refresh corrects the position during layout, when nothing
      // may be marked for a rebuild.
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) _offset.value = pixels;
        });
      } else {
        _offset.value = pixels;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final padding = (widget.headerPadding ??
            EdgeInsets.fromLTRB(24.w, top + 10.h, 24.w, 16.h))
        .resolve(Directionality.of(context));
    final titleBar = widget.titleBar;
    final barHeight = widget.titleBarHeight;
    // The glass strip covers the clock, and the title row when there is one.
    final strip = titleBar == null ? top : padding.top + barHeight + 8;
    const snow = BoxDecoration(color: AppColors.snow);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AuroraPage.overlayStyle,
      child: CupertinoPageScaffold(
        backgroundColor: AppColors.snow,
        resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
        child: Stack(
          children: [
            // The sky seen when the page is pulled down past its top.
            ValueListenableBuilder(
              valueListenable: _offset,
              builder:
                  (context, offset, _) => Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: math.max(0, 140 - offset),
                    child: const ColoredBox(color: AppColors.skyPurple),
                  ),
            ),
            Positioned.fill(
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: CustomScrollView(
                  key: widget.scrollKey,
                  controller: widget.controller,
                  keyboardDismissBehavior: widget.keyboardDismissBehavior,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    if (widget.onRefresh != null)
                      CupertinoTheme(
                        data: CupertinoTheme.of(
                          context,
                        ).copyWith(brightness: Brightness.dark),
                        child: CupertinoSliverRefreshControl(
                          onRefresh: widget.onRefresh,
                        ),
                      ),
                    _CoveredTop(strip),
                    SliverToBoxAdapter(
                      child: AuroraSky(
                        key: _sky,
                        fox: widget.fox,
                        foxWidth: widget.foxWidth,
                        foxX: widget.foxX,
                        child: Padding(
                          padding:
                              titleBar == null
                                  ? padding
                                  : padding + EdgeInsets.only(top: barHeight),
                          child: widget.header,
                        ),
                      ),
                    ),
                    for (final sliver in widget.slivers)
                      DecoratedSliver(decoration: snow, sliver: sliver),
                  ],
                ),
              ),
            ),
            if (strip > 0)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: strip,
                child: ValueListenableBuilder(
                  valueListenable: _offset,
                  builder: (context, offset, _) {
                    // Once shown, it takes the taps meant for the bar, so
                    // they don't open a row hidden under it. It has to stay
                    // translucent: drags on it still scroll the page.
                    final tap = offset > 0 ? () {} : null;
                    return GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      excludeFromSemantics: true,
                      onTap: tap,
                      onLongPress: tap,
                      child: IgnorePointer(
                        child: _GlassStrip(
                          (offset / 24).clamp(0, 1).toDouble(),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (titleBar != null)
              Positioned(
                left: padding.left,
                right: padding.right,
                top: padding.top,
                bottom: 0,
                child: Flow(
                  clipBehavior: Clip.none,
                  delegate: _FollowPull(_offset, _sky, barHeight),
                  children: [titleBar],
                ),
              ),
            if (widget.floating != null)
              Positioned(
                right: 20.w,
                bottom: MediaQuery.paddingOf(context).bottom + 18.h,
                child: widget.floating!,
              ),
          ],
        ),
      ),
    );
  }
}

/// Tells the scroll view that its top [height] is covered by the title bar,
/// so whatever is scrolled into view (by a screen reader, a focus change or
/// `ensureVisible`) stops below it. It takes no space and paints nothing.
class _CoveredTop extends LeafRenderObjectWidget {
  final double height;

  const _CoveredTop(this.height);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCoveredTop(height);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCoveredTop renderObject,
  ) => renderObject.height = height;
}

class _RenderCoveredTop extends RenderSliver {
  _RenderCoveredTop(this._height);

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  @override
  void performLayout() =>
      geometry = SliverGeometry(maxScrollObstructionExtent: _height);
}

/// The night glass behind the clock and the title bar. [shown] runs from 0,
/// at the top of the page, to 1.
class _GlassStrip extends StatelessWidget {
  final double shown;

  const _GlassStrip(this.shown);

  @override
  Widget build(BuildContext context) {
    if (shown == 0) return const SizedBox.expand();
    final solid = MediaQuery.highContrastOf(context);
    // It fades in through its colours and blur: inside an Opacity, a
    // BackdropFilter can't see the page.
    return ClipRect(
      child: BackdropFilter(
        filter: glassFilter(sigma: 16, strength: shown),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.skyPurple.withValues(
                  alpha: (solid ? 1 : .88) * shown,
                ),
                AppColors.skyIndigo.withValues(alpha: (solid ? 1 : .8) * shown),
              ],
            ),
            border: Border(
              bottom: BorderSide(
                color: AppColors.white.withValues(alpha: .22 * shown),
              ),
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Moves the title bar down with the sky when the page is pulled down or
/// refreshing, so the spinner shows above it, and pins it otherwise.
class _FollowPull extends FlowDelegate {
  final ValueNotifier<double> offset;
  final GlobalKey sky;
  final double height;

  _FollowPull(this.offset, this.sky, this.height) : super(repaint: offset);

  // The rest of the page's height is only room to move into: a child
  // outside its parent can't be tapped.
  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: constraints.maxWidth, height: height);

  @override
  void paintChildren(FlowPaintingContext context) {
    var down = 0.0;
    final box = sky.currentContext?.findRenderObject();
    if (box is RenderBox && box.attached) {
      final page = RenderAbstractViewport.maybeOf(box);
      if (page != null) {
        down = math.max(0, box.localToGlobal(Offset.zero, ancestor: page).dy);
      }
    }
    context.paintChild(0, transform: Matrix4.translationValues(0, down, 0));
  }

  @override
  bool shouldRelayout(_FollowPull oldDelegate) => oldDelegate.height != height;

  @override
  bool shouldRepaint(_FollowPull oldDelegate) =>
      oldDelegate.offset != offset || oldDelegate.sky != sky;
}

/// Fills the rest of an [AuroraPage] with [child] (an empty state, an error or
/// a spinner), centred above the tab bar the page runs under.
class AuroraFill extends StatelessWidget {
  final Widget child;

  const AuroraFill({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SliverFillRemaining(
    hasScrollBody: false,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: child,
    ),
  );
}

/// A pushed page's title row, for [AuroraPage.titleBar]: Back, a centred [title] and up to
/// two [actions]. The title is a screen-reader heading.
class AuroraTitleBar extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final List<Widget> actions;

  const AuroraTitleBar({
    super.key,
    required this.title,
    this.onBack,
    this.actions = const [],
  });

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final side =
        (SkyIconButton.size + _gap) * math.max(1, actions.length) - _gap;
    return Row(
      children: [
        SizedBox(
          width: side,
          child: Align(
            alignment: Alignment.centerLeft,
            child: BackChevronButton(onPressed: onBack),
          ),
        ),
        Expanded(
          child: Semantics(
            header: true,
            // Capped like a system navigation bar's title: between the
            // buttons, much larger text would cut most titles off.
            // Drags on it reach the page below.
            child: IgnorePointer(
              child: Text(
                title,
                textAlign: TextAlign.center,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.25),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: side,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: _gap,
            children: actions,
          ),
        ),
      ],
    );
  }
}

/// A tab's title row, for [AuroraPage.titleBar]: a large title and an
/// optional [trailing] button. Its text is capped like a system navigation
/// bar's, since the row's height is fixed.
class AuroraTabTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const AuroraTabTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: SizedBox(
        height: kMinInteractiveDimensionCupertino,
        child: Row(
          spacing: 12.w,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                // A pull on the title still pulls the page.
                child: IgnorePointer(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      title,
                      maxLines: 1,
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 26.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
