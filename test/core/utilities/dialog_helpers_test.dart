import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/common/widgets/toast.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';

/// Pushes a second page on top of the home page and returns that page's
/// context, so a stray pop would be visible as the page disappearing.
Future<BuildContext> pumpTwoPages(WidgetTester tester) async {
  final navigatorKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    CupertinoApp(
      navigatorKey: navigatorKey,
      home: const CupertinoPageScaffold(child: Center(child: Text('Home'))),
    ),
  );
  late BuildContext pageContext;
  navigatorKey.currentState!.push(
    CupertinoPageRoute<void>(
      builder: (context) {
        pageContext = context;
        return const CupertinoPageScaffold(
          child: Center(child: Text('Detail')),
        );
      },
    ),
  );
  await tester.pumpAndSettle();
  return pageContext;
}

/// Tracks the root navigator's route stack.
class StackObserver extends NavigatorObserver {
  final List<Route<dynamic>> stack = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      stack.add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      stack.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      stack.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : stack.indexOf(oldRoute);
    if (i >= 0 && newRoute != null) stack[i] = newRoute;
  }
}

/// The loading spinner animates forever, so pumpAndSettle would time out
/// while a loading dialog is shown; pump past the route transition instead.
const spinnerSettle = Duration(milliseconds: 600);

void main() {
  tearDown(() {
    Toast.dismiss();
  });

  testWidgets('closeDialog with no loading dialog does not pop the page', (
    tester,
  ) async {
    final context = await pumpTwoPages(tester);

    DialogHelpers.closeDialog(context);
    DialogHelpers.closeDialog(context);
    await tester.pumpAndSettle();

    expect(find.text('Detail'), findsOneWidget);
    expect(find.byType(CupertinoAlertDialog), findsNothing);
  });

  testWidgets('closeDialog removes only the loading dialog', (tester) async {
    final context = await pumpTwoPages(tester);

    DialogHelpers.showLoading(context, 'Saving');
    await tester.pump(spinnerSettle);
    expect(find.text('Saving'), findsOneWidget);
    expect(DialogHelpers.isLoadingShown, isTrue);

    DialogHelpers.closeDialog(context);
    await tester.pumpAndSettle();
    expect(find.text('Saving'), findsNothing);
    expect(find.text('Detail'), findsOneWidget);
    expect(DialogHelpers.isLoadingShown, isFalse);

    // A second close must not pop the page.
    DialogHelpers.closeDialog(context);
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);
  });

  testWidgets(
    'showError after showLoading leaves the page plus one error dialog',
    (tester) async {
      final context = await pumpTwoPages(tester);

      DialogHelpers.showLoading(context, 'Saving');
      await tester.pump(spinnerSettle);
      DialogHelpers.showError(context, 'Something went wrong');
      await tester.pumpAndSettle();

      expect(find.text('Saving'), findsNothing);
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Detail'), findsOneWidget);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      expect(find.text('Detail'), findsOneWidget);
    },
  );

  testWidgets('showError after showLoading: exactly base route + error', (
    tester,
  ) async {
    final observer = StackObserver();
    late BuildContext homeContext;
    await tester.pumpWidget(
      CupertinoApp(
        navigatorObservers: [observer],
        home: Builder(
          builder: (context) {
            homeContext = context;
            return const CupertinoPageScaffold(child: Text('Home'));
          },
        ),
      ),
    );
    expect(observer.stack, hasLength(1));
    final base = observer.stack.single;

    DialogHelpers.showLoading(homeContext, 'Saving');
    await tester.pump(spinnerSettle);
    expect(observer.stack, hasLength(2));

    DialogHelpers.showError(homeContext, 'Failed');
    await tester.pumpAndSettle();
    expect(observer.stack, hasLength(2));
    expect(observer.stack.first, same(base));
    expect(observer.stack.last, isA<CupertinoDialogRoute<void>>());
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Saving'), findsNothing);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(observer.stack, [base]);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('showError without a loading dialog keeps the page', (
    tester,
  ) async {
    final context = await pumpTwoPages(tester);

    DialogHelpers.showError(context, 'Nope');
    await tester.pumpAndSettle();
    expect(find.text('Nope'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);
    expect(find.byType(CupertinoAlertDialog), findsNothing);
  });

  testWidgets('showSuccess closes loading and runs onPressed after OK', (
    tester,
  ) async {
    final context = await pumpTwoPages(tester);
    var pressed = 0;

    DialogHelpers.showLoading(context, 'Saving');
    await tester.pump(spinnerSettle);
    DialogHelpers.showSuccess(context, 'Saved', onPressed: () => pressed++);
    await tester.pumpAndSettle();

    expect(find.text('Saving'), findsNothing);
    expect(find.text('Saved'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(pressed, 1);
    expect(find.text('Detail'), findsOneWidget);
    expect(find.byType(CupertinoAlertDialog), findsNothing);
  });

  testWidgets('showLoading twice keeps a single loading dialog', (
    tester,
  ) async {
    final context = await pumpTwoPages(tester);

    DialogHelpers.showLoading(context, 'One');
    DialogHelpers.showLoading(context, 'Two');
    await tester.pump(spinnerSettle);
    expect(find.byType(CupertinoAlertDialog), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);

    DialogHelpers.closeDialog(context);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoAlertDialog), findsNothing);
    expect(find.text('Detail'), findsOneWidget);
  });

  group('showConfirm', () {
    testWidgets('returns true on confirm', (tester) async {
      final context = await pumpTwoPages(tester);
      final result = DialogHelpers.showConfirm(
        context,
        title: 'Delete?',
        message: 'This cannot be undone.',
        confirmLabel: 'Delete',
        destructive: true,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(await result, isTrue);
      expect(find.text('Detail'), findsOneWidget);
    });

    testWidgets('returns false on cancel', (tester) async {
      final context = await pumpTwoPages(tester);
      final result = DialogHelpers.showConfirm(
        context,
        title: 'Sign out?',
        message: 'You will need to sign in again.',
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirm'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await result, isFalse);
      expect(find.text('Detail'), findsOneWidget);
    });
  });

  group('showActionSheet', () {
    testWidgets('returns the tapped value', (tester) async {
      final context = await pumpTwoPages(tester);
      final result = DialogHelpers.showActionSheet<String>(
        context,
        title: 'Saving',
        actions: const [('Edit', false, 'edit'), ('Delete', true, 'delete')],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(await result, 'delete');
      expect(find.text('Detail'), findsOneWidget);
    });

    testWidgets('returns null on cancel', (tester) async {
      final context = await pumpTwoPages(tester);
      final result = DialogHelpers.showActionSheet<int>(
        context,
        actions: const [('One', false, 1)],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await result, isNull);
      expect(find.text('Detail'), findsOneWidget);
    });
  });

  group('inside a nested tab navigator', () {
    /// A tab scaffold whose tab pushed a Detail page on its own navigator;
    /// returns the Detail context. [root] observes the root navigator.
    Future<BuildContext> pumpNested(
      WidgetTester tester,
      StackObserver root,
    ) async {
      final tabNavigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        CupertinoApp(
          navigatorObservers: [root],
          home: CupertinoTabScaffold(
            tabBar: CupertinoTabBar(
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(CupertinoIcons.home),
                  label: 'A',
                ),
                BottomNavigationBarItem(
                  icon: Icon(CupertinoIcons.person),
                  label: 'B',
                ),
              ],
            ),
            tabBuilder:
                (_, index) => CupertinoTabView(
                  navigatorKey: index == 0 ? tabNavigatorKey : null,
                  builder:
                      (_) => CupertinoPageScaffold(
                        child: Center(child: Text('Tab $index')),
                      ),
                ),
          ),
        ),
      );
      late BuildContext detailContext;
      tabNavigatorKey.currentState!.push(
        CupertinoPageRoute<void>(
          builder: (context) {
            detailContext = context;
            return const CupertinoPageScaffold(
              child: Center(child: Text('Detail')),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      return detailContext;
    }

    testWidgets('showLoading lands on the root navigator; closeDialog keeps '
        'the nested page', (tester) async {
      final root = StackObserver();
      final context = await pumpNested(tester, root);
      expect(root.stack, hasLength(1));
      expect(
        Navigator.of(context),
        isNot(same(Navigator.of(context, rootNavigator: true))),
      );

      DialogHelpers.showLoading(context, 'Saving');
      await tester.pump(spinnerSettle);
      expect(root.stack, hasLength(2));
      expect(root.stack.last, isA<CupertinoDialogRoute<void>>());
      expect(find.text('Saving'), findsOneWidget);

      DialogHelpers.closeDialog(context);
      await tester.pumpAndSettle();
      expect(root.stack, hasLength(1));
      expect(find.text('Saving'), findsNothing);
      expect(find.text('Detail'), findsOneWidget);

      DialogHelpers.closeDialog(context);
      await tester.pumpAndSettle();
      expect(find.text('Detail'), findsOneWidget);
    });

    testWidgets('showError after showLoading: root gets one error dialog, '
        'OK leaves the nested page', (tester) async {
      final root = StackObserver();
      final context = await pumpNested(tester, root);

      DialogHelpers.showLoading(context, 'Saving');
      await tester.pump(spinnerSettle);
      DialogHelpers.showError(context, 'Failed');
      await tester.pumpAndSettle();
      expect(root.stack, hasLength(2));
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('Saving'), findsNothing);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(root.stack, hasLength(1));
      expect(find.text('Detail'), findsOneWidget);
      expect(find.byType(CupertinoAlertDialog), findsNothing);
    });
  });

  testWidgets('showToast shows a message that auto-dismisses', (tester) async {
    final context = await pumpTwoPages(tester);
    DialogHelpers.showToast(context, 'Account created');
    await tester.pump();
    expect(find.text('Account created'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Account created'), findsNothing);
    expect(find.text('Detail'), findsOneWidget);
  });
}
