import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/glass.dart';

import '../../../helpers/pump_app.dart';

void main() {
  testWidgets('Back stays in reach when a long page is scrolled', (
    tester,
  ) async {
    var backs = 0;
    await tester.pumpApp(
      AuroraPage(
        titleBar: AuroraTitleBar(title: 'Settings', onBack: () => backs++),
        header: const Text('Header'),
        slivers: const [SliverToBoxAdapter(child: SizedBox(height: 3000))],
      ),
    );
    final back = find.byType(BackChevronButton);
    final before = tester.getRect(back);
    expect(
      tester.getTopLeft(find.text('Header')).dy,
      greaterThanOrEqualTo(before.bottom),
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pumpAndSettle();

    expect(find.text('Header').hitTestable(), findsNothing);
    expect(tester.getRect(back), before);
    await tester.tap(back);
    expect(backs, 1);
  });

  testWidgets('The glass strip comes in behind the title bar on scroll', (
    tester,
  ) async {
    await tester.pumpApp(
      const AuroraPage(
        titleBar: AuroraTabTitle('Savings'),
        header: Text('Header'),
        slivers: [SliverToBoxAdapter(child: SizedBox(height: 3000))],
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();

    final strip = tester.getRect(find.byType(BackdropFilter));
    final title = tester.getRect(find.byType(AuroraTabTitle));
    expect(strip.top, 0);
    expect(strip.bottom, greaterThanOrEqualTo(title.bottom));
  });

  testWidgets('The title moves down with a pull and while refreshing', (
    tester,
  ) async {
    final done = Completer<void>();
    var taps = 0;
    await tester.pumpApp(
      AuroraPage(
        onRefresh: () => done.future,
        titleBar: AuroraTabTitle(
          'Savings',
          trailing: SkyPillButton(label: 'New goal', onPressed: () => taps++),
        ),
        header: const Text('Header'),
        slivers: const [SliverToBoxAdapter(child: SizedBox(height: 3000))],
      ),
    );
    double gap() =>
        tester.getTopLeft(find.text('Header')).dy -
        tester.getBottomLeft(find.byType(AuroraTabTitle)).dy;
    final top = tester.getTopLeft(find.byType(AuroraTabTitle)).dy;
    final rest = gap();

    final finger = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      tester.getTopLeft(find.byType(AuroraTabTitle)).dy,
      greaterThan(top + 60),
    );
    expect(gap(), closeTo(rest, .5));

    await finger.up();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      tester.getTopLeft(find.byType(AuroraTabTitle)).dy,
      greaterThan(top + 40),
    );
    expect(gap(), closeTo(rest, .5));
    await tester.tap(find.text('New goal'));
    expect(taps, 1);

    done.complete();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(AuroraTabTitle)).dy, top);
  });

  testWidgets('A dimmed sky button is announced as disabled', (tester) async {
    await tester.pumpApp(
      const Center(
        child: SkyIconButton(
          icon: CupertinoIcons.back,
          semanticLabel: 'Previous period',
          onPressed: null,
        ),
      ),
    );
    expect(
      tester
          .widget<Opacity>(
            find
                .descendant(
                  of: find.byType(SkyIconButton),
                  matching: find.byType(Opacity),
                )
                .last,
          )
          .opacity,
      lessThan(1),
    );
    expect(
      tester.getSemantics(find.byType(SkyIconButton)),
      isSemantics(
        label: 'Previous period',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    expect(tester.getSize(find.byType(SkyGlass)), const Size.square(44));
  });

  testWidgets("The page runs behind Android's navigation bar", (tester) async {
    await tester.pumpApp(const AuroraPage(slivers: []));
    final style =
        tester
            .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
              find.byType(AnnotatedRegion<SystemUiOverlayStyle>).last,
            )
            .value;
    expect(style.systemNavigationBarColor, CupertinoColors.transparent);
    expect(style.systemNavigationBarContrastEnforced, isFalse);
    expect(style.systemNavigationBarIconBrightness, Brightness.dark);
  });

  group('over a scrolled list', () {
    late List<String> hits;

    Future<ScrollController> pumpList(WidgetTester tester) async {
      hits = [];
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpApp(
        AuroraPage(
          controller: controller,
          titleBar: const AuroraTabTitle('Transactions'),
          header: const SizedBox(height: 100),
          slivers: [
            SliverList.builder(
              itemCount: 60,
              itemBuilder:
                  (context, i) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => hits.add('tap $i'),
                    onLongPress: () => hits.add('hold $i'),
                    child: SizedBox(height: 60, child: Text('Row $i')),
                  ),
            ),
          ],
        ),
      );
      controller.jumpTo(900);
      await tester.pump();
      return controller;
    }

    testWidgets('the title takes taps but lets drags scroll', (tester) async {
      final controller = await pumpList(tester);
      final title = tester.getCenter(find.text('Transactions'));

      await tester.tapAt(title);
      await tester.longPressAt(title);
      await tester.pumpAndSettle();
      expect(hits, isEmpty);

      await tester.dragFrom(title, const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(controller.offset, lessThan(800));

      await tester.tap(find.text('Row 15'));
      expect(hits, ['tap 15']);
    });

    testWidgets('a row scrolled into view stops below the title', (
      tester,
    ) async {
      await pumpList(tester);
      // Built but above the fold, as when a screen reader steps back.
      final row = find.text('Row 9', skipOffstage: false);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(row).dy,
        greaterThanOrEqualTo(
          tester.getBottomLeft(find.byType(AuroraTabTitle)).dy,
        ),
      );
    });
  });

  testWidgets('Scrolling during a refresh does not make the title jump', (
    tester,
  ) async {
    final done = Completer<void>();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpApp(
      AuroraPage(
        controller: controller,
        onRefresh: () => done.future,
        titleBar: const AuroraTabTitle('Savings'),
        header: const Text('Header'),
        slivers: const [SliverToBoxAdapter(child: SizedBox(height: 3000))],
      ),
    );
    final top = tester.getTopLeft(find.byType(AuroraTabTitle)).dy;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final resting = tester.getTopLeft(find.byType(AuroraTabTitle)).dy;
    expect(resting, greaterThan(top + 40));

    controller.jumpTo(controller.offset + 5);
    await tester.pump();
    expect(
      tester.getTopLeft(find.byType(AuroraTabTitle)).dy,
      closeTo(resting - 5, .5),
    );

    controller.jumpTo(300);
    await tester.pump();
    expect(tester.getTopLeft(find.byType(AuroraTabTitle)).dy, top);
    done.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('The glass strip fades in without a flash', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final shot = GlobalKey();
    await tester.pumpApp(
      RepaintBoundary(
        key: shot,
        child: AuroraPage(
          controller: controller,
          titleBar: const AuroraTabTitle('Savings'),
          header: const SizedBox(height: 300),
          slivers: const [SliverToBoxAdapter(child: SizedBox(height: 3000))],
        ),
      ),
    );

    // The strip's purple corner, away from its text and edge.
    Future<List<int>> corner() async {
      final boundary =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = (await image.toByteData())!;
        final at = (12 * image.width + 12) * 4;
        image.dispose();
        return [for (var i = 0; i < 3; i++) bytes.getUint8(at + i)];
      }))!;
    }

    final rest = await corner();
    controller.jumpTo(1);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsOneWidget);
    final started = await corner();
    for (var i = 0; i < 3; i++) {
      expect(started[i], closeTo(rest[i], 8), reason: '$rest then $started');
    }
  });
}
