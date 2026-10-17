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
