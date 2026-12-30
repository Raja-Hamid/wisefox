import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/app.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/amount_entry.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_form_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_row.dart';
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
    DateTime Function()? clock,
  }) {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Widget screen = MainTransactionsScreen(
      clock: clock ?? () => now,
      initialKind: kind,
    );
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

  /// Picks [period] from the period button's sheet.
  Future<void> choosePeriod(WidgetTester tester, String period) async {
    await tapKey(tester, 'transactions-period');
    expect(find.byType(CupertinoActionSheet), findsOneWidget);
    await tapKey(tester, 'period-$period');
    expect(find.byType(CupertinoActionSheet), findsNothing);
  }

  String periodLabel(WidgetTester tester) =>
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('transactions-period')),
              matching: find.byType(Text),
            ),
          )
          .data!;

  /// Types [amount] on the form's number pad, replacing what is there.
  Future<void> typeAmount(WidgetTester tester, String amount) async {
    await tester.longPress(find.byKey(const ValueKey('keypad-delete')));
    await tester.pumpAndSettle();
    for (final c in amount.split('')) {
      await tester.tap(find.byKey(ValueKey('keypad-${c == '.' ? 'dot' : c}')));
      await tester.pump();
    }
  }

  Finder inForm(String text) => find.descendant(
    of: find.byType(AmountDisplay),
    matching: find.text(text),
  );

  Finder field(String key) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(CupertinoTextField),
  );

  group('lists', () {
    testWidgets('shows this month\'s incomes newest first with count and '
        'total', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);

      expect(text(tester, 'transactions-count'), '2 incomes');
      expect(periodLabel(tester), 'This month');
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
        tester.getTopLeft(newer).dy,
        lessThan(tester.getTopLeft(older).dy),
      );
      expect(
        find.descendant(of: newer, matching: find.text('+2,000')),
        findsOneWidget,
      );
      expect(find.text('Thursday 12 March'), findsOneWidget);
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
        tester.getTopLeft(newer).dy,
        lessThan(tester.getTopLeft(older).dy),
      );
    });

    testWidgets('the period filter changes the count and total', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);

      await choosePeriod(tester, 'lastMonth');
      expect(text(tester, 'transactions-count'), '1 income');
      expect(periodLabel(tester), 'Last month');
      expect(text(tester, 'transactions-total'), 'Rs. 500');

      await choosePeriod(tester, 'last3Months');
      expect(text(tester, 'transactions-count'), '3 incomes');
      expect(periodLabel(tester), 'Last 3 months');
      expect(text(tester, 'transactions-total'), 'Rs. 12,500');

      await choosePeriod(tester, 'thisYear');
      expect(text(tester, 'transactions-total'), 'Rs. 12,500');

      await choosePeriod(tester, 'all');
      expect(text(tester, 'transactions-count'), '4 incomes');
      expect(periodLabel(tester), 'All time');
      expect(text(tester, 'transactions-total'), 'Rs. 12,550');
    });

    testWidgets('the Spendings segment lists spendings with their totals', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready(currency: 'USD'));
      await pump(tester);
      await tester.tap(find.text('Spendings'));
      await tester.pumpAndSettle();

      expect(text(tester, 'transactions-count'), '1 spending');
      expect(periodLabel(tester), 'This month');
      expect(text(tester, 'transactions-total'), r'$250');
      expect(
        find.byKey(const ValueKey('transaction-spending-s-1')),
        findsOneWidget,
      );
      expect(find.text('Coffee'), findsOneWidget);

      await choosePeriod(tester, 'all');
      expect(text(tester, 'transactions-total'), r'$350');
    });

    testWidgets('groups a day\'s entries under its name and total', (
      tester,
    ) async {
      SpendingEntity spending(String id, double amount, DateTime date) =>
          SpendingEntity(
            id: id,
            category: SpendingCategory.food,
            amount: amount,
            description: 'Item $id',
            date: date,
          );
      when(() => bloc.state).thenReturn(
        ready(
          withSpendings: [
            spending('a', 100, DateTime(2026, 3, 15, 9)),
            spending('b', 50.5, DateTime(2026, 3, 15)),
            spending('c', 7, DateTime(2026, 3, 14, 23, 59)),
            spending('d', 8, DateTime(2025, 12, 28, 12)),
          ],
        ),
      );
      await pump(tester, kind: TransactionKind.spending);
      await choosePeriod(tester, 'all');

      final headers =
          tester
              .widgetList<TransactionDayHeader>(
                find.byType(TransactionDayHeader),
              )
              .toList();
      expect(headers.map((h) => h.heading), [
        'Today',
        'Yesterday',
        'Sunday 28 December 2025',
      ]);
      expect(headers.map((h) => h.total), [150.5, 7, 8]);
      expect(find.text('150.50'), findsOneWidget);
      double top(Finder f) => tester.getTopLeft(f).dy;
      Finder row(String id) => find.byKey(ValueKey('transaction-spending-$id'));
      final order = [
        find.text('Today'),
        row('a'),
        row('b'),
        find.text('Yesterday'),
        row('c'),
        find.text('Sunday 28 December 2025'),
        row('d'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(top(order[i]), greaterThan(top(order[i - 1])));
      }
    });

    testWidgets('moves on at midnight with no data change', (tester) async {
      var current = DateTime(2026, 3, 31, 23, 59, 30);
      when(() => bloc.state).thenReturn(
        ready(
          withIncomes: [
            IncomeEntity(
              id: 'late',
              type: IncomeType.salary,
              amount: 10,
              date: DateTime(2026, 3, 31, 20),
            ),
          ],
        ),
      );
      await pump(tester, clock: () => current);
      expect(find.text('Today'), findsOneWidget);
      expect(text(tester, 'transactions-count'), '1 income');

      current = DateTime(2026, 4, 1, 0, 0, 30);
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(find.text('No incomes this month'), findsOneWidget);
      await choosePeriod(tester, 'all');
      expect(find.text('Yesterday'), findsOneWidget);
    });

    testWidgets('builds only the rows on screen', (tester) async {
      when(() => bloc.state).thenReturn(
        ready(
          withIncomes: [
            for (var i = 0; i < 3000; i++)
              IncomeEntity(
                id: 'i-$i',
                type: IncomeType.other,
                amount: 1,
                date: DateTime(2026, 3, 15 - i ~/ 3, 8),
              ),
          ],
        ),
      );
      await pump(tester);
      await choosePeriod(tester, 'all');
      expect(text(tester, 'transactions-count'), '3000 incomes');
      expect(
        find.byType(TransactionRow, skipOffstage: false).evaluate().length,
        lessThan(40),
      );
    });

    testWidgets('cancelling the period sheet keeps the period', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      await tapKey(tester, 'transactions-period');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(periodLabel(tester), 'This month');
      expect(text(tester, 'transactions-count'), '2 incomes');
    });

    testWidgets('a row reads its category, amount, date and description', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      when(() => bloc.state).thenReturn(ready());
      await pump(tester, kind: TransactionKind.spending);
      expect(
        find.bySemanticsLabel('Food, -Rs. 250, 14 Mar 2026, Coffee'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Add spending'), findsOneWidget);
      semantics.dispose();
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
      await choosePeriod(tester, 'all');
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

    testWidgets('a failed refresh keeps the list and shows Retry', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(
        ready().copyWith(
          status: DashboardStatus.failure,
          loadError: () => 'Offline',
        ),
      );
      await pump(tester);
      expect(find.text('Offline'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('transaction-income-i-new')),
        findsOneWidget,
      );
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
      expect(find.text('Add spending'), findsOneWidget);

      await tapKey(tester, 'transaction-category-shopping');
      await typeAmount(tester, '99.99');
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

    testWidgets('tapping a row opens it for editing and sends Update', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('transaction-income-i-new')));
      await tester.pumpAndSettle();
      expect(find.text('Edit income'), findsOneWidget);
      expect(inForm('2,000'), findsOneWidget);

      await typeAmount(tester, '2500');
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
      expect(find.text('Edit income'), findsOneWidget);
      expect(inForm('10,000'), findsOneWidget);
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
    /// The total lines up with the title, and the period button with the
    /// segmented control's right edge.
    void expectSummaryAligned(WidgetTester tester) {
      final control = tester.getRect(
        find.byType(SkySegmentedControl<TransactionKind>),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('transactions-total'))).left,
        moreOrLessEquals(control.left, epsilon: 0.5),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('transactions-period'))).right,
        moreOrLessEquals(control.right, epsilon: 0.5),
      );
    }

    testWidgets('on a small screen the last row scrolls clear of the + '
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

    testWidgets('rows fit their text at 160% text size on a small screen', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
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

    testWidgets('meets the tap target and label guidelines on a small '
        'screen', (tester) async {
      final semantics = tester.ensureSemantics();
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      tester.view.physicalSize = const Size(720, 1280);
      tester.view.devicePixelRatio = 2;
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('the period total and button line up with the control', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      expectSummaryAligned(tester);
    });

    for (final width in [393.0, 375.0]) {
      testWidgets('"104 spendings" and "Last 3 months" are not cut off next to '
          'a 6-digit total at ${width.toInt()} px', (tester) async {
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
        await choosePeriod(tester, 'last3Months');

        expect(text(tester, 'transactions-count'), '104 spendings');
        expect(periodLabel(tester), 'Last 3 months');
        expect(text(tester, 'transactions-total'), 'Rs. 189,436');
        for (final finder in [
          find.byKey(const ValueKey('transactions-count')),
          find.text('Last 3 months'),
        ]) {
          final label = tester.renderObject<RenderParagraph>(finder);
          expect(label.didExceedMaxLines, isFalse);
        }
        expectSummaryAligned(tester);
      });
    }

    testWidgets('a short total (Rs. 0) lines up too', (tester) async {
      when(
        () => bloc.state,
      ).thenReturn(ready(withIncomes: const [], withSpendings: const []));
      await pump(tester);
      expect(text(tester, 'transactions-total'), 'Rs. 0');
      expectSummaryAligned(tester);
    });
  });
}
