import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/app_assets.dart';

import '../../../helpers/pump_app.dart';

Widget _page(Widget child) =>
    CupertinoPageScaffold(child: Center(child: child));

void main() {
  group('UserAvatar', () {
    test('initialOf', () {
      expect(UserAvatar.initialOf(null), '?');
      expect(UserAvatar.initialOf(''), '?');
      expect(UserAvatar.initialOf('   '), '?');
      expect(UserAvatar.initialOf(' raja'), 'R');
      expect(UserAvatar.initialOf('élan'), 'É');
    });

    testWidgets('empty name shows ?', (tester) async {
      await tester.pumpApp(_page(const UserAvatar(firstName: '')));
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('null name and url shows ?', (tester) async {
      await tester.pumpApp(_page(const UserAvatar()));
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('name shows its first initial', (tester) async {
      await tester.pumpApp(_page(const UserAvatar(firstName: 'demo')));
      expect(find.text('D'), findsOneWidget);
    });

    testWidgets('shows the initial while the image loads', (tester) async {
      await tester.pumpApp(
        _page(
          const UserAvatar(
            firstName: 'Fox',
            avatarUrl: 'https://example.invalid/loading.png',
          ),
        ),
      );
      // The request has not finished, so nothing is decoded yet.
      expect(find.byKey(const ValueKey('user-avatar-image')), findsOneWidget);
      expect(find.text('F'), findsOneWidget);
    });

    testWidgets('broken image falls back to the initial', (tester) async {
      await tester.pumpApp(
        _page(
          const UserAvatar(
            firstName: 'Fox',
            avatarUrl: 'https://example.invalid/a.png',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('F'), findsOneWidget);
    });
  });

  testWidgets('EmptyState shows title, message and action', (tester) async {
    var tapped = 0;
    await tester.pumpApp(
      _page(
        EmptyState(
          asset: AppAssets.emptyWallet,
          title: 'No incomes yet',
          message: 'Add your first income',
          actionLabel: 'Add income',
          onAction: () => tapped++,
        ),
      ),
    );
    expect(find.text('No incomes yet'), findsOneWidget);
    expect(find.text('Add your first income'), findsOneWidget);
    await tester.tap(find.text('Add income'));
    expect(tapped, 1);
  });

  testWidgets('EmptyState with glyph and no action', (tester) async {
    await tester.pumpApp(
      _page(const EmptyState(icon: CupertinoIcons.tray, title: 'Nothing')),
    );
    expect(find.byIcon(CupertinoIcons.tray), findsOneWidget);
    expect(find.byType(CupertinoButton), findsNothing);
  });

  testWidgets('ErrorRetry calls onRetry', (tester) async {
    var retries = 0;
    await tester.pumpApp(
      _page(
        ErrorRetry(message: "Can't reach the server", onRetry: () => retries++),
      ),
    );
    expect(find.text("Can't reach the server"), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });
}
