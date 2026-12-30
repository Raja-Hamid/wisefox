import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// The app's night sky with its northern lights, over a snow line, behind
/// [child]. It takes [child]'s height (plus the snow), so large text makes it
/// grow instead of overflowing.
///
/// The snow has the page's background colour, so content placed right below
/// continues it. With [fox], the WiseFox fox sits on the snow at [foxX] (0
/// left, 1 right).
class AuroraSky extends StatelessWidget {
  final Widget child;
  final bool fox;

  /// The fox's width in logical pixels (pass a ScreenUtil value).
  final double? foxWidth;
  final double foxX;

  /// Height of the snow band under [child]. 0 leaves the sky bare.
  final double? snowHeight;

  const AuroraSky({
    super.key,
    required this.child,
    this.fox = false,
    this.foxWidth,
    this.foxX = 0.86,
    this.snowHeight,
  });

  @override
  Widget build(BuildContext context) {
    final snow = snowHeight ?? 40.h;
    final width = foxWidth ?? 74.r;
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              isComplex: true,
              painter: AuroraPainter(snowHeight: snow),
            ),
          ),
        ),
        if (fox)
          Positioned.fill(
            child: IgnorePointer(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final height = width * 101 / 88;
                  final feet =
                      constraints.maxHeight -
                      snow +
                      AuroraPainter.snowOffset(foxX, snow);
                  return Stack(
                    children: [
                      Positioned(
                        left: constraints.maxWidth * foxX - width / 2,
                        // A few pixels into the snow, so the fox sits on it.
                        top: feet - height + 4.h,
                        child: SvgPicture.asset(
                          AppAssets.logo,
                          width: width,
                          height: height,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: snow),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ],
    );
  }
}

/// Paints the sky, its glows, the light ribbon, the stars and the snow line.
class AuroraPainter extends CustomPainter {
  final double snowHeight;

  const AuroraPainter({this.snowHeight = 0});

  /// How far below the top of the snow band the snow's surface is at [t]
  /// (0 left, 1 right): a crest near each side and a dip in the middle.
  static double snowOffset(double t, double snowHeight) =>
      snowHeight * (0.32 - 0.3 * math.cos(2 * math.pi * (t - 0.18) / 0.68));

  static const List<(double, double, double)> _stars = [
    (.08, .17, 1), (.19, .33, .8), (.30, .10, 1.2), (.39, .24, .7), //
    (.50, .14, 1), (.59, .32, .8), (.69, .08, 1.1), (.77, .22, .7),
    (.88, .14, 1.2), (.94, .35, .8), (.13, .47, .7), (.86, .49, .9),
    (.55, .46, .6), (.04, .30, .8), (.66, .55, .6), (.36, .52, .7),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.skyPurple, AppColors.skyIndigo, AppColors.skyBlue],
          stops: [0, .45, 1],
        ).createShader(rect),
    );

    final w = size.width / 390;
    final h = size.height / 400;
    void glow(Color color, double x, double y, double rx, double ry) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x * w, y * h),
          width: rx * 2 * w,
          height: ry * 2 * h,
        ),
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 42 * w),
      );
    }

    glow(AppColors.glowPurple.withValues(alpha: .45), 40, 20, 180, 120);
    glow(AppColors.glowBlue.withValues(alpha: .6), 380, 250, 170, 120);

    final ribbon =
        Path()
          ..moveTo(-20 * w, 322 * h)
          ..cubicTo(80 * w, 195 * h, 150 * w, 352 * h, 230 * w, 242 * h)
          ..cubicTo(280 * w, 172 * h, 330 * w, 112 * h, 420 * w, 162 * h);
    // The opacity is in the colours: on a device, Impeller ignores a
    // ColorFilter on a blurred shader stroke, which test renders do apply.
    Shader lights(double opacity) => LinearGradient(
      colors: [
        for (final color in const [
          AppColors.chartLilac,
          AppColors.glowTeal,
          AppColors.auroraGreen,
        ])
          color.withValues(alpha: opacity),
      ],
    ).createShader(rect);
    // Capped, so a full-screen sky gets the same soft ribbon as a header.
    final thickness = math.min(h, 1.3) * w;
    canvas.drawPath(
      ribbon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 60 * thickness
        ..shader = lights(.32)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 26 * w),
    );
    canvas.drawPath(
      ribbon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12 * thickness
        ..shader = lights(.36)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * w),
    );

    for (final (i, (x, y, r)) in _stars.indexed) {
      canvas.drawCircle(
        Offset(x * size.width, y * size.height),
        r * w,
        Paint()
          ..color = CupertinoColors.white.withValues(alpha: .35 + .2 * (i % 3)),
      );
    }

    if (snowHeight > 0) {
      final top = size.height - snowHeight;
      final snow = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 48; i++) {
        final t = i / 48;
        snow.lineTo(t * size.width, top + snowOffset(t, snowHeight));
      }
      snow
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(snow, Paint()..color = AppColors.snow);
    }
    canvas.restore();
    if (snowHeight > 0) {
      // A pixel past the edge, so no hairline shows between the sky and the
      // content below when the edge falls between two physical pixels.
      canvas.drawRect(
        Rect.fromLTWH(0, size.height - 1, size.width, 2),
        Paint()..color = AppColors.snow,
      );
    }
  }

  @override
  bool shouldRepaint(AuroraPainter oldDelegate) =>
      oldDelegate.snowHeight != snowHeight;
}
