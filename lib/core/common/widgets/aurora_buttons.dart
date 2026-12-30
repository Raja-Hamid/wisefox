import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/glass.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// How an [AuroraButton] looks.
enum AuroraButtonStyle {
  /// Lilac with dark text: the one main action of a screen or sheet.
  primary,

  /// Pale lilac with indigo text, next to a primary button.
  secondary,

  /// Red with white text: deleting things for good.
  danger,
}

/// The app's full-width pill button (put it in an Expanded for half width).
/// Disabled when [onPressed] is null.
class AuroraButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AuroraButtonStyle style;

  const AuroraButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = AuroraButtonStyle.primary,
  });

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (style) {
      AuroraButtonStyle.primary => (AppColors.lilac, AppColors.night),
      AuroraButtonStyle.secondary => (AppColors.lilacSoft, AppColors.indigo),
      AuroraButtonStyle.danger => (AppColors.danger, AppColors.white),
    };
    return MergeSemantics(
      child: Semantics(
        enabled: onPressed != null,
        child: SizedBox(
          width: double.infinity,
          child: CupertinoButton(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
            minimumSize: Size(
              kMinInteractiveDimensionCupertino,
              52.h < kMinInteractiveDimensionCupertino
                  ? kMinInteractiveDimensionCupertino
                  : 52.h,
            ),
            borderRadius: BorderRadius.circular(100),
            color: background,
            disabledColor: background.withValues(alpha: .5),
            onPressed: onPressed,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    onPressed == null
                        ? foreground.withValues(alpha: .45)
                        : foreground,
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A glass pill button on the sky ("New goal", "This month").
class SkyPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  const SkyPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(kMinInteractiveDimensionCupertino),
      onPressed: onPressed,
      child: SkyGlass(
        child: Container(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimensionCupertino,
          ),
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18.r, color: AppColors.white),
                SizedBox(width: 8.w),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The round add button, of green glass. [semanticLabel] says what it adds.
class AddFab extends StatelessWidget {
  final String semanticLabel;
  final VoidCallback onPressed;

  const AddFab({
    super.key,
    required this.semanticLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final size = 60.r;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.incomeText.withValues(alpha: .3),
            blurRadius: 24,
            // Only around the button: seen through it, it greys the glass.
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: glassFilter(),
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: Size.square(size),
            onPressed: onPressed,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.auroraGreen.withValues(
                  alpha: MediaQuery.highContrastOf(context) ? 1 : .78,
                ),
                border: Border.all(
                  color: AppColors.white.withValues(alpha: .75),
                ),
              ),
              child: Icon(
                CupertinoIcons.add,
                size: 26.r,
                color: AppColors.night,
                semanticLabel: semanticLabel,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A segmented control on the sky: a white thumb on a glass track.
/// [keyOf] puts a key on each label, for tests.
class SkySegmentedControl<T extends Object> extends StatelessWidget {
  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final Key? Function(T value)? keyOf;

  const SkySegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.keyOf,
  });

  static const double _inset = 4;

  /// How tall it is at the current text size, for a pinned title bar.
  static double heightOf(BuildContext context) =>
      2 * _inset +
      math.max(
        kMinInteractiveDimensionCupertino,
        MediaQuery.textScalerOf(context).scale(15.sp) * 1.5,
      );

  @override
  Widget build(BuildContext context) {
    final values = segments.keys.toList();
    final index = values.indexOf(selected);
    final last = values.length - 1;
    const pill = BorderRadius.all(Radius.circular(100));
    return SkyGlass(
      child: Padding(
        padding: const EdgeInsets.all(_inset),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                duration:
                    MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment(last < 1 ? 0 : 2 * index / last - 1, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / values.length,
                  heightFactor: 1,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: pill,
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final value in values)
                  Expanded(child: _segment(value, segments[value]!)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment(T value, String label) {
    final isSelected = value == selected;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!isSelected) onChanged(value);
          },
          child: Container(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimensionCupertino,
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              label,
              key: keyOf?.call(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isSelected ? AppColors.indigo : AppColors.white,
                fontSize: 15.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
