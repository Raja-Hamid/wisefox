import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/common/widgets/glass_tab_bar.dart';

void main() {
  late List<int> taps;
  late CupertinoTabController controller;
  late double covered;

  setUp(() {
    taps = [];
    covered = 0;
    controller = CupertinoTabController();
  });

  tearDown(() => controller.dispose());

  Future<void> pump(WidgetTester tester, {double safeBottom = 34}) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding(bottom: safeBottom);
    tester.view.viewPadding = FakeViewPadding(bottom: safeBottom);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder:
              (context) => CupertinoTabScaffold(
                controller: controller,
                tabBar: GlassTabBar(
                  height: GlassTabBar.heightOf(context),
                  onTap: taps.add,
                  items: [
                    for (final name in ['One', 'Two', 'Three', 'Four'])
                      BottomNavigationBarItem(
                        label: name,
                        icon: const Icon(CupertinoIcons.flag),
                        activeIcon: const Icon(CupertinoIcons.flag_fill),
                      ),
                  ],
                ),
                tabBuilder:
                    (_, index) => Builder(
                      builder: (context) {
                        covered = MediaQuery.paddingOf(context).bottom;
                        return Center(child: Text('page $index'));
                      },
                    ),
              ),
        ),
      ),
    );
  }

  Finder tab(int index) => find.byKey(ValueKey('tab-$index'));

  testWidgets('a tap opens the tab and fills its icon', (tester) async {
    await pump(tester);
    await tester.tap(tab(2));
    await tester.pumpAndSettle();

    expect(controller.index, 2);
    expect(taps, [2]);
    expect(
      find.descendant(
        of: tab(2),
        matching: find.byIcon(CupertinoIcons.flag_fill),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(CupertinoIcons.flag_fill), findsOneWidget);
  });

  testWidgets('dragging along the bar opens the tab it is dropped on', (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(tester.getCenter(tab(0)));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(27, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.index, 0, reason: 'nothing opens before the drop');
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.index, 3);
    expect(taps, [3]);
  });

  testWidgets('a drag dropped where it began is not a tap', (tester) async {
    await pump(tester);
    final gesture = await tester.startGesture(tester.getCenter(tab(0)));
    await gesture.moveBy(const Offset(60, 0));
    await gesture.moveBy(const Offset(-60, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.index, 0);
    expect(taps, isEmpty);
  });

  testWidgets('a drag the system cancels opens nothing', (tester) async {
    await pump(tester);
    final gesture = await tester.startGesture(tester.getCenter(tab(0)));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(27, 0));
    }
    await gesture.cancel();
    await tester.pumpAndSettle();

    expect(controller.index, 0);
    expect(taps, isEmpty);
  });

  testWidgets('with reduced motion the highlight does not slide', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pump(tester);
    await tester.tap(tab(3));
    await tester.pump();
    await tester.pump();

    expect(controller.index, 3);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('pages learn how much the bar covers', (tester) async {
    for (final safeBottom in [0.0, 34.0, 48.0]) {
      await pump(tester, safeBottom: safeBottom);
      expect(covered, closeTo(874 - tester.getRect(tab(0)).top, 1));
      // Android's navigation buttons stay clear of the capsule.
      if (defaultTargetPlatform == TargetPlatform.android) {
        expect(tester.getRect(tab(0)).bottom, lessThan(874 - safeBottom));
      }
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('tabs are announced with their place and selection', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(
      tester.getSemantics(tab(0)),
      matchesSemantics(
        label: 'One',
        hint: 'Tab 1 of 4',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });
}
