// Shared helpers for the on-device tests in integration_test/.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps frames until [finder] matches (spinners never let pumpAndSettle
/// finish).
Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  final texts = find
      .byType(Text)
      .evaluate()
      .map((e) => (e.widget as Text).data)
      .whereType<String>()
      .join(' | ');
  final screens = tester.allWidgets
      .map((w) => w.runtimeType.toString())
      .where(
        (n) =>
            n.endsWith('Screen') || n.contains('Error') || n.endsWith('Shell'),
      )
      .toSet()
      .join(', ');
  throw TestFailure(
    'Timed out waiting for $finder. On screen: $texts. Widgets: $screens',
  );
}

/// Scrolls [finder] into view and taps it once its position has stopped
/// moving. On a device the keyboard slides in or out over a few frames and
/// the form sheets resize with it, so a tap aimed at a position measured
/// mid-animation can miss. A keyboard that opens late can also cover the
/// target without moving it, so it must be hittable too, not just still.
Future<void> tapWhenSteady(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  await pumpUntil(tester, finder);
  final end = DateTime.now().add(timeout);
  Offset? last;
  var steady = 0;
  while (DateTime.now().isBefore(end) && steady < 3) {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 100));
    final center = tester.getCenter(finder);
    final hittable = finder.hitTestable().evaluate().isNotEmpty;
    steady = hittable && center == last ? steady + 1 : 0;
    last = center;
  }
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 300));
}

/// Types [amount] ("1250.50") on a money sheet's number pad, replacing what
/// is there. Call it before typing in the sheet's text field: the pad is
/// hidden while the system keyboard is open.
Future<void> typeAmount(WidgetTester tester, String amount) async {
  final delete = find.byKey(const ValueKey('keypad-delete'));
  await pumpUntil(tester, delete);
  // The sheet slides in; wait until it rests.
  await tester.pump(const Duration(milliseconds: 600));
  await tester.longPress(delete);
  await tester.pump(const Duration(milliseconds: 100));
  for (final character in amount.split('')) {
    final name = character == '.' ? 'dot' : character;
    await tester.tap(find.byKey(ValueKey('keypad-$name')));
    await tester.pump(const Duration(milliseconds: 50));
  }
}
