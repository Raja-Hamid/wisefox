import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// Blurs what is behind and lifts its colours, as glass does. For the few
/// controls that content scrolls under: each one costs a pass over the screen.
ui.ImageFilter glassFilter([double sigma = 14]) => ui.ImageFilter.compose(
  outer: const ColorFilter.matrix(<double>[
    1.473, -.429, -.044, 0, 0, //
    -.127, 1.171, -.044, 0, 0,
    -.127, -.429, 1.556, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  inner: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
);

/// A glass capsule (a disc when square) for controls on the sky: brighter at
/// the top left, with light caught along its rim.
///
/// It doesn't blur: the sky has nothing sharp to blur, and a page can hold
/// several of these.
class SkyGlass extends StatelessWidget {
  final Widget child;

  const SkyGlass({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const _SkyGlassPainter(), child: child);
}

class _SkyGlassPainter extends CustomPainter {
  const _SkyGlassPainter();

  static LinearGradient _light(List<double> alphas) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [for (final a in alphas) AppColors.white.withValues(alpha: a)],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final radius = Radius.circular(size.shortestSide / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()..shader = _light(const [.18, .07]).createShader(rect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(.5), radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = _light(const [.6, .2, .38]).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_SkyGlassPainter oldDelegate) => false;
}

/// A round glass button on the sky (Back, edit, delete, sign out). Dimmed
/// when [onPressed] is null.
class SkyIconButton extends StatelessWidget {
  static const double size = kMinInteractiveDimensionCupertino;

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Color color;

  const SkyIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.color = AppColors.white,
  });

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      enabled: onPressed != null,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(size),
        onPressed: onPressed,
        child: Opacity(
          opacity: onPressed == null ? .35 : 1,
          child: SkyGlass(
            child: SizedBox.square(
              dimension: size,
              child: Icon(
                icon,
                size: 22,
                color: color,
                semanticLabel: semanticLabel,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
