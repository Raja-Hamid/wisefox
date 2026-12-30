import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

/// A category name in a card's header row ("Pocket Money", "Transportation").
///
/// The name wraps to at most two lines, breaking only between words. When
/// a single word is wider than the line ("Transportation" in a narrow
/// card, or at a large text size), the whole name shrinks until that word
/// fits, so no word is broken or cut off with an ellipsis.
class CardTitle extends StatelessWidget {
  final String text;
  final TextStyle style;

  const CardTitle(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final merged = DefaultTextStyle.of(context).style.merge(style);
        final fontSize = merged.fontSize ?? 14;
        var scale = 1.0;
        if (constraints.maxWidth.isFinite) {
          final widest = _widestWord(context, merged);
          if (widest > constraints.maxWidth) {
            // A hair under the exact ratio, so rounding never tips the
            // word back over the line.
            scale = constraints.maxWidth / widest * 0.99;
          }
        }
        return Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(fontSize: fontSize * scale, height: 1.15),
        );
      },
    );
  }

  double _widestWord(BuildContext context, TextStyle style) {
    var widest = 0.0;
    for (final word in text.trim().split(RegExp(r'\s+'))) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }
}
