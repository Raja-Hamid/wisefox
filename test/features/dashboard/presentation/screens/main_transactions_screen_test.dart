import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/app.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_form_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transactions_segment.dart';

import '../../../../helpers/pump_app.dart';

class MockDashboardBloc extends MockBloc<DashboardEvent, DashboardState>
    implements DashboardBloc {}

/// 10:30 on 15 Mar 2026, local time.
final DateTime now = DateTime(2026, 3, 15, 10, 30);

final incomes = [
  IncomeEntity(
    id: 'i-new',
    type: IncomeType.freelance,
    amount: 2000,
    date: DateTime(2026, 3, 12),
  ),
  IncomeEntity(
    id: 'i-old',
    type: IncomeType.salary,
    amount: 10000,
    date: DateTime(2026, 3, 1),
  ),
  IncomeEntity(
    id: 'i-feb',
    type: IncomeType.business,
    amount: 500,
    date: DateTime(2026, 2, 20),
  ),
  IncomeEntity(
    id: 'i-2025',
    type: IncomeType.pocketMoney,
    amount: 50,
    date: DateTime(2025, 6, 1),
  ),
];

final spendings = [
  SpendingEntity(
    id: 's-1',
    category: SpendingCategory.food,
    amount: 250,
    description: 'Coffee',
    date: DateTime(2026, 3, 14),
  ),
  SpendingEntity(
    id: 's-2',
    category: SpendingCategory.transportation,
    amount: 100,
    description: 'Uber',
    date: DateTime(2026, 2, 3),
  ),
];

void main() {
  late MockDashboardBloc bloc;

  setUpAll(() async {
    registerFallbackValue(const DashboardRefreshed());
    // The real font, for the tests that measure text: the test font draws
    // every glyph 1em wide, far wider than Plus Jakarta Sans.
    final loader = FontLoader('Plus Jakarta Sans');
    for (final file in [
      'Plus-Jakarta-Sans.ttf',
      'Plus-Jakarta-Sans-Bold.ttf',
    ]) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });
  setUp(() => bloc = MockDashboardBloc());

  DashboardState ready({
    List<IncomeEntity>? withIncomes,
    List<SpendingEntity>? withSpendings,
    String? currency,
  }) => DashboardState(
    status: DashboardStatus.ready,
    user: UserEntity(id: 'u-1', firstName: 'Ayesha', currency: currency),
    incomes: withIncomes ?? incomes,
    spendings: withSpendings ?? spendings,
  );

  Future<void> pump(
    WidgetTester tester, {
    TransactionKind kind = TransactionKind.income,
    ValueNotifier<TransactionKind>? scope,
    bool appFont = false,
  }) {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Widget screen = MainTransactionsScreen(clock: () => now, initialKind: kind);
    if (scope != null) {
      screen = TransactionsSegmentScope(notifier: scope, child: screen);
    }
    if (appFont) {
      screen = DefaultTextStyle.merge(
        style: WiseFoxApp.theme.textTheme.textStyle,
        child: screen,
      );
    }
    return tester.pumpApp(
      screen,
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
  }

  String text(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(ValueKey(key))).data!;

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(CupertinoTextField),
  );

  group('lists', () {
    testWidgets('shows this month\'s incomes newest first with count and '
        'total', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);

      expect(text(tester, 'transactions-count'), '2 incomes · This month');
      expect(text(tester, 'transactions-total'), 'Rs. 12,000');
      final newer = find.byKey(const ValueKey('transaction-income-i-new'));
      final older = find.byKey(const ValueKey('transaction-income-i-old'));
      expect(newer, findsOneWidget);
      expect(older, findsOneWidget);
      expect(
        find.byKey(const ValueKey('transaction-income-i-feb')),
        findsNothing,
      );
      expect(
        tester.getTopLeft(newer).dx,
        lessThan(tester.getTopLeft(older).dx),
      );
      expect(find.text('Rs. 2,000'), findsOneWidget);
      expect(find.text('12 Mar 2026'), findsOneWidget);
    });

    testWidgets('sorts newest first even when the state is not', (
      tester,
    ) async {
      when(
        () => bloc.state,
      ).thenReturn(ready(withIncomes: incomes.reversed.toList()));
      await pump(tester);
      final newer = find.byKey(const ValueKey('transaction-income-i-new'));
      final older = find.byKey(const ValueKey('transaction-income-i-old'));
      expect(
        tester.getTopLeft(newer).dx,
        lessThan(tester.getTopLeft(older).dx),
      );
    });

    testWidgets('the period filter changes the count and total', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);

      await tapKey(tester, 'period-lastMonth');
      expect(text(tester, 'transactions-count'), '1 income · Last month');
      expect(text(tester, 'transactions-total'), 'Rs. 500');

      await tapKey(tester, 'period-last3Months');
      expect(text(tester, 'transactions-count'), '3 incomes · Last 3 months');
      expect(text(tester, 'transactions-total'), 'Rs. 12,500');

      await tapKey(tester, 'period-thisYear');
      expect(text(tester, 'transactions-total'), 'Rs. 12,500');

      await tapKey(tester, 'period-all');
      expect(text(tester, 'transactions-count'), '4 incomes · All');
      expect(text(tester, 'transactions-total'), 'Rs. 12,550');
    });

    testWidgets('the Spendings segment lists spendings with their totals', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready(currency: 'USD'));
      await pump(tester);
      await tester.tap(find.text('Spendings'));
      await tester.pumpAndSettle();

      expect(text(tester, 'transactions-count'), '1 spending · This month');
      expect(text(tester, 'transactions-total'), r'-$250');
      expect(
        find.byKey(const ValueKey('transaction-spending-s-1')),
        findsOneWidget,
      );
      expect(find.text('Coffee'), findsOneWidget);

      await tapKey(tester, 'period-all');
      expect(text(tester, 'transactions-total'), r'-$350');
    });

    testWidgets('an empty period shows an empty state', (tester) async {
      when(
        () => bloc.state,
      ).thenReturn(ready(withIncomes: const [], withSpendings: const []));
      await pump(tester);
      expect(find.byKey(const ValueKey('transactions-empty')), findsOneWidget);
      expect(find.text('No incomes this month'), findsOneWidget);
      expect(text(tester, 'transactions-total'), 'Rs. 0');

      await tester.tap(find.text('Spendings'));
      await tester.pumpAndSettle();
      expect(find.text('No spendings this month'), findsOneWidget);
      await tapKey(tester, 'period-all');
      expect(find.text('No spendings yet'), findsOneWidget);
      expect(find.byType(EmptyState), findsOneWidget);
    });

    testWidgets('a failed first fetch shows Retry', (tester) async {
      when(() => bloc.state).thenReturn(
        const DashboardState(
          status: DashboardStatus.failure,
          loadError: 'Offline',
        ),
      );
      await pump(tester);
      expect(find.byType(ErrorRetry), findsOneWidget);
      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const DashboardRefreshed())).called(1);
    });

    testWidgets('the shell scope picks the segment, and the control writes '
        'back to it', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      final scope = ValueNotifier(TransactionKind.spending);
      addTearDown(scope.dispose);
      await pump(tester, scope: scope);
      expect(
        find.byKey(const ValueKey('transaction-spending-s-1')),
        findsOneWidget,
      );

      scope.value = TransactionKind.income;
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('transaction-income-i-new')),
        findsOneWidget,
      );

      await tester.tap(find.text('Spendings'));
      await tester.pumpAndSettle();
      expect(scope.value, TransactionKind.spending);
    });
  });

  group('changes', () {
    testWidgets('+ opens the form and sends Add with the entry', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester, kind: TransactionKind.spending);
      await tester.tap(find.byKey(const ValueKey('transactions-add')));
      await tester.pumpAndSettle();
      expect(find.text('Add Spending'), findsOneWidget);

      await tapKey(tester, 'transaction-category-shopping');
      await tester.enterText(field('transaction-amount'), '99.99');
      await tester.enterText(field('transaction-description'), 'Shoes');
      await tapKey(tester, 'transaction-save');

      verify(
        () => bloc.add(
          AddSpendingRequested(
            entity: SpendingEntity(
              category: SpendingCategory.shopping,
              amount: 99.99,
              description: 'Shoes',
              date: now,
            ),
          ),
        ),
      ).called(1);
    });

    testWidgets('tapping a card opens it for editing and sends Update', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('transaction-income-i-new')));
      await tester.pumpAndSettle();
      expect(find.text('Edit Income'), findsOneWidget);
      expect(find.text('2000'), findsOneWidget);

      await tester.enterText(field('transaction-amount'), '2500');
      await tapKey(tester, 'transaction-save');
      verify(
        () => bloc.add(
          UpdateIncomeRequested(entity: incomes.first.copyWith(amount: 2500)),
        ),
      ).called(1);
    });

    testWidgets('saving an unchanged entry sends nothing', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('transaction-income-i-new')));
      await tester.pumpAndSettle();
      await tapKey(tester, 'transaction-save');
      expect(find.byType(TransactionFormSheet), findsNothing);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('long-press → Delete asks first, then sends Delete', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester, kind: TransactionKind.spending);
      await tester.longPress(
        find.byKey(const ValueKey('transaction-spending-s-1')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActionSheet), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this spending?'), findsOneWidget);
      verifyNever(() => bloc.add(any()));

      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
      await tester.pumpAndSettle();
      verify(
        () => bloc.add(const DeleteSpendingRequested(id: 's-1')),
      ).called(1);
    });

    testWidgets('cancelling the delete confirmation sends nothing', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      await tester.longPress(
        find.byKey(const ValueKey('transaction-income-i-old')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this income?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('long-press → Edit opens the edit form', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      await tester.longPress(
        find.byKey(const ValueKey('transaction-income-i-old')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Income'), findsOneWidget);
      expect(find.text('10000'), findsOneWidget);
    });

    testWidgets('long-press → Delete income sends DeleteIncomeRequested', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      await tester.longPress(
        find.byKey(const ValueKey('transaction-income-i-old')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
      await tester.pumpAndSettle();
      verify(
        () => bloc.add(const DeleteIncomeRequested(id: 'i-old')),
      ).called(1);
    });
  });

  group('layout', () {
    void expectTotalAtRightEdge(WidgetTester tester) {
      final total = find.byKey(const ValueKey('transactions-total'));
      final row = find.ancestor(of: total, matching: find.byType(Row)).first;
      expect(
        tester.getRect(total).right,
        moreOrLessEquals(tester.getRect(row).right, epsilon: 0.5),
      );
    }

    testWidgets('on a small screen the last card scrolls clear of the + '
        'button', (tester) async {
      when(() => bloc.state).thenReturn(
        ready(
          withIncomes: [
            for (var i = 0; i < 9; i++)
              IncomeEntity(
                id: 'i-$i',
                type: IncomeType.salary,
                amount: 100.0 + i,
                date: DateTime(2026, 3, 14 - i),
              ),
          ],
        ),
      );
      await pump(tester);
      // 720x1280 at 320 dpi: 360x640 logical.
      tester.view.physicalSize = const Size(720, 1280);
      tester.view.devicePixelRatio = 2;
      await tester.pumpAndSettle();

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      final last = tester.getRect(
        find.byKey(const ValueKey('transaction-income-i-8')),
      );
      final add = tester.getRect(
        find.byKey(const ValueKey('transactions-add')),
      );
      expect(last.bottom, lessThanOrEqualTo(add.top));
    });

    for (final kind in TransactionKind.values) {
      testWidgets('long ${kind.name} category names are shown in full, not '
          'ellipsized', (tester) async {
        when(() => bloc.state).thenReturn(
          ready(
            withSpendings: [
              SpendingEntity(
                id: 's-t',
                category: SpendingCategory.transportation,
                amount: 10,
                description: 'Bus',
                date: DateTime(2026, 3, 10),
              ),
              SpendingEntity(
                id: 's-e',
                category: SpendingCategory.entertainment,
                amount: 10,
                description: 'Film',
                date: DateTime(2026, 3, 9),
              ),
            ],
            withIncomes: [
              IncomeEntity(
                id: 'i-p',
                type: IncomeType.pocketMoney,
                amount: 10,
                date: DateTime(2026, 3, 9),
              ),
            ],
          ),
        );
        await pump(tester, kind: kind);
        final names =
            kind == TransactionKind.income
                ? ['Pocket Money']
                : ['Transportation', 'Entertainment'];
        for (final name in names) {
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(name),
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: name);
        }
      });
    }

    testWidgets('cards fit their text at 130% text size on a small screen', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      when(() => bloc.state).thenReturn(
        ready(
          withIncomes: [
            for (final (i, type) in IncomeType.values.indexed)
              IncomeEntity(
                id: 'i-$i',
                type: type,
                amount: 123456.78,
                description: 'A long description of this income',
                date: DateTime(2026, 3, 14 - i),
              ),
          ],
        ),
      );
      await pump(tester);
      tester.view.physicalSize = const Size(720, 1280);
      tester.view.devicePixelRatio = 2;
      // Any overflow fails the test.
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('transaction-income-i-0')),
        findsOneWidget,
      );
    });

    testWidgets('the period total is right-aligned', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      expectTotalAtRightEdge(tester);
    });

    for (final width in [393.0, 375.0]) {
      testWidgets('"104 spendings · Last 3 months" is not cut off next to a '
          '6-digit total at ${width.toInt()} px', (tester) async {
        when(() => bloc.state).thenReturn(
          ready(
            withSpendings: [
              for (var i = 0; i < 104; i++)
                SpendingEntity(
                  id: 's-$i',
                  category: SpendingCategory.food,
                  amount: 1821.5,
                  description: 'Lunch',
                  date: DateTime(2026, 3, 14, 12 - i * 12),
                ),
            ],
          ),
        );
        await pump(tester, kind: TransactionKind.spending, appFont: true);
        tester.view.physicalSize = Size(width * 3, 873 * 3);
        await tester.pumpAndSettle();
        await tapKey(tester, 'period-last3Months');

        expect(
          text(tester, 'transactions-count'),
          '104 spendings · Last 3 months',
        );
        expect(text(tester, 'transactions-total'), '-Rs. 189,436');
        final label = tester.renderObject<RenderParagraph>(
          find.byKey(const ValueKey('transactions-count')),
        );
        expect(label.didExceedMaxLines, isFalse);
        expectTotalAtRightEdge(tester);
      });
    }

    testWidgets('a short total (Rs. 0) is right-aligned too', (tester) async {
      when(
        () => bloc.state,
      ).thenReturn(ready(withIncomes: const [], withSpendings: const []));
      await pump(tester);
      expect(text(tester, 'transactions-total'), 'Rs. 0');
      expectTotalAtRightEdge(tester);
    });
  });
}
