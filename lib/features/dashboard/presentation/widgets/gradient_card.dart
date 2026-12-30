import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';

/// A rounded card on the app's gradient.
///
/// Give it a fixed [height], or a [minHeight] when the content may need more
/// room (large system font sizes): the card is then at least that tall and
/// grows with its child instead of overflowing.
class GradientCard extends StatelessWidget {
  final double? height;
  final double? minHeight;
  final EdgeInsetsGeometry padding;
  final Widget child;
  const GradientCard({
    super.key,
    this.height,
    this.minHeight,
    required this.padding,
    required this.child,
  }) : assert(
         (height == null) != (minHeight == null),
         'Pass exactly one of height and minHeight',
       );

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return ClipRRect(
      borderRadius: BorderRadius.all(Radius.circular(20.r)),
      child:
          height != null
              ? SizedBox(
                width: double.infinity,
                height: height,
                child: BackgroundGradient(child: content),
              )
              // BackgroundGradient fills its parent, so it sits behind the
              // content, which alone decides the height beyond the minimum.
              : ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: minHeight!,
                ),
                // passthrough hands the min height to the content, so a
                // centred Column stays centred in a card taller than it.
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    const Positioned.fill(child: BackgroundGradient()),
                    content,
                  ],
                ),
              ),
    );
  }
}
