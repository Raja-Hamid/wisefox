import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:wisefox/core/common/widgets/glass.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// A floating tab bar in the style of iOS 26: a frosted glass capsule that
/// the page scrolls under, with a highlight on the open tab that slides
/// between tabs and follows a finger dragged along the bar.
///
/// It extends [CupertinoTabBar] only so that [CupertinoTabScaffold] accepts
/// it. The scaffold adds the covered height to the pages' bottom
/// `MediaQuery` padding, so pages pad their end by that to clear the bar.
class GlassTabBar extends CupertinoTabBar {
  static const double capsuleHeight = 62;
  static const double _sideMargin = 21;

  const GlassTabBar({
    super.key,
    required super.items,
    super.onTap,
    super.currentIndex,
    required super.height,
  });

  /// The capsule's distance from the bottom of the screen. On iOS it reaches
  /// into the home indicator's area, as the system bar does; Android's
  /// navigation buttons need their whole area.
  static double marginOf(BuildContext context) {
    final safe = MediaQuery.viewPaddingOf(context).bottom;
    return defaultTargetPlatform == TargetPlatform.iOS
        ? math.max(safe - 13, 12)
        : safe + 10;
  }

  /// The [height] to pass: what the bar covers above the safe area, which
  /// the scaffold adds itself.
  static double heightOf(BuildContext context) =>
      capsuleHeight +
      marginOf(context) -
      MediaQuery.viewPaddingOf(context).bottom;

  @override
  bool opaque(BuildContext context) => false;

  @override
  GlassTabBar copyWith({
    Key? key,
    List<BottomNavigationBarItem>? items,
    Color? backgroundColor,
    Color? activeColor,
    Color? inactiveColor,
    double? iconSize,
    double? height,
    Border? border,
    int? currentIndex,
    ValueChanged<int>? onTap,
  }) => GlassTabBar(
    key: key ?? this.key,
    items: items ?? this.items,
    height: height ?? this.height,
    currentIndex: currentIndex ?? this.currentIndex,
    onTap: onTap ?? this.onTap,
  );

  @override
  Widget build(BuildContext context) {
    final margin = marginOf(context);
    return SizedBox(
      height: capsuleHeight + margin,
      child: Stack(
        children: [
          // What scrolls below the capsule fades into the snow.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.snow.withValues(alpha: 0),
                      AppColors.snow.withValues(alpha: .9),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: _sideMargin,
            right: _sideMargin,
            top: 0,
            height: capsuleHeight,
            child: _Capsule(
              items: items,
              currentIndex: currentIndex,
              onTap: onTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _Capsule extends StatefulWidget {
  final List<BottomNavigationBarItem> items;
  final int currentIndex;
  final ValueChanged<int>? onTap;

  const _Capsule({
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  State<_Capsule> createState() => _CapsuleState();
}

class _CapsuleState extends State<_Capsule>
    with SingleTickerProviderStateMixin {
  static const double _inset = 4;
  static final BorderRadius _radius = BorderRadius.circular(100);

  /// The highlight's place, in tabs from the left.
  late final AnimationController _place = AnimationController.unbounded(
    vsync: this,
    value: widget.currentIndex.toDouble(),
  );
  bool _dragging = false;

  /// The system took the touch over (an app switch, say) during a drag. The
  /// recognizer reports that as a normal end.
  bool _cancelled = false;

  bool get _still =>
      MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.reduceMotionOf(context);

  int get _last => widget.items.length - 1;

  @override
  void didUpdateWidget(_Capsule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex && !_dragging) {
      _settle(widget.currentIndex);
    }
  }

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  void _settle(int index) {
    final target = index.toDouble();
    if (_still) {
      _place.value = target;
      return;
    }
    _place.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(mass: 1, stiffness: 320, ratio: .82),
        _place.value,
        target,
        0,
        snapToEnd: true,
      ),
    );
  }

  void _dragTo(double x, double slot) =>
      _place.value = ((x - _inset) / slot - .5).clamp(0, _last).toDouble();

  void _endDrag({required bool select}) {
    final index = select ? _place.value.round() : widget.currentIndex;
    setState(() => _dragging = false);
    _settle(index);
    // Dropped where it started, it is not a tap on the open tab.
    if (index != widget.currentIndex) widget.onTap?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    // More solid when the system asks for contrast.
    final tint = MediaQuery.highContrastOf(context) ? 1.0 : .66;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.night.withValues(alpha: .14),
            blurRadius: 28,
            // Only around the capsule: seen through it, it greys the glass.
            // No offset, which would leave a second edge below the capsule.
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: BackdropFilter(
          filter: glassFilter(),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: tint),
              borderRadius: _radius,
              // The light caught by the glass's rim.
              border: Border.all(color: AppColors.white.withValues(alpha: .85)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slot =
                    (constraints.maxWidth - 2 * _inset) / widget.items.length;
                return Listener(
                  onPointerCancel: (_) => _cancelled = true,
                  child: GestureDetector(
                    onHorizontalDragStart: (details) {
                      _cancelled = false;
                      _place.stop();
                      setState(() => _dragging = true);
                      _dragTo(details.localPosition.dx, slot);
                    },
                    onHorizontalDragUpdate:
                        (details) => _dragTo(details.localPosition.dx, slot),
                    onHorizontalDragEnd: (_) => _endDrag(select: !_cancelled),
                    excludeFromSemantics: true,
                    child: AnimatedBuilder(
                      animation: _place,
                      builder: (context, _) => _tabs(context, slot),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabs(BuildContext context, double slot) {
    // While dragging, the tab under the highlight lights up.
    final lit = _dragging ? _place.value.round() : widget.currentIndex;
    return Stack(
      children: [
        Positioned(
          left: _inset + _place.value * slot,
          top: _inset,
          bottom: _inset,
          width: slot,
          child: AnimatedScale(
            scale: _dragging ? 1.06 : 1,
            duration:
                _still ? Duration.zero : const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.indigo.withValues(alpha: .12),
                borderRadius: _radius,
              ),
            ),
          ),
        ),
        Positioned.fill(
          left: _inset,
          right: _inset,
          child: Row(
            children: [
              for (final (index, item) in widget.items.indexed)
                Expanded(child: _tab(context, index, item, index == lit)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tab(
    BuildContext context,
    int index,
    BottomNavigationBarItem item,
    bool lit,
  ) {
    final color = lit ? AppColors.indigo : AppColors.ink;
    void tap() => widget.onTap?.call(index);
    // Switching tabs doesn't take the focus from a text field.
    return TextFieldTapRegion(
      child: Semantics(
        key: ValueKey('tab-$index'),
        container: true,
        button: true,
        selected: index == widget.currentIndex,
        label: item.label,
        hint: CupertinoLocalizations.of(
          context,
        ).tabSemanticsLabel(tabIndex: index + 1, tabCount: widget.items.length),
        onTap: tap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconTheme(
                data: IconThemeData(color: color, size: 25),
                child: lit ? item.activeIcon : item.icon,
              ),
              const SizedBox(height: 2),
              Text(
                item.label ?? '',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: CupertinoTheme.of(
                  context,
                ).textTheme.tabLabelTextStyle.copyWith(
                  color: color,
                  fontSize: 10.5,
                  height: 1.2,
                  letterSpacing: -.1,
                  fontWeight: lit ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
