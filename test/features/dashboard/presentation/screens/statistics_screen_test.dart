import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/widgets/glass.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/screens/statistics_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/statistics_period_scope.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/stats_card.dart';

import '../../../../helpers/pump_app.dart';

class MockDashboardBloc extends MockBloc<DashboardEvent, DashboardState>
    implements DashboardBloc {}

/// Sunday 18 Oct 2026, noon (local).
final DateTime today = DateTime(2026, 10, 18, 12);

SpendingEntity spent(
  String id,
  SpendingCategory category,
  double amount,
  DateTime date,
) => SpendingEntity(
  id: id,
  category: category,
  description: '$id item',
  amount: amount,
  date: date,
);

IncomeEntity earned(String id, IncomeType type, double amount, DateTime date) =>
    IncomeEntity(id: id, type: type, amount: amount, date: date);

/// October: spendings of 600 (food, week 2), 300 (shopping) and 100
/// (transport, today), incomes from four sources. September: one spending
/// of 500 and a salary of 4000. August and earlier are empty.
final List<SpendingEntity> spendings = [
  spent('s-3', SpendingCategory.transportation, 100, DateTime(2026, 10, 18, 9)),
  spent('s-2', SpendingCategory.shopping, 300, DateTime(2026, 10, 12, 18)),
  spent('s-1', SpendingCategory.food, 600, DateTime(2026, 10, 5, 13)),
  spent('s-0', SpendingCategory.food, 500, DateTime(2026, 9, 10, 13)),
];

final List<IncomeEntity> incomes = [
  earned('i-4', IncomeType.pocketMoney, 250, DateTime(2026, 10, 12)),
  earned('i-3', IncomeType.business, 500, DateTime(2026, 10, 11)),
  earned('i-2', IncomeType.freelance, 1000, DateTime(2026, 10, 10)),
  earned('i-1', IncomeType.salary, 5000, DateTime(2026, 10, 1)),
  earned('i-0', IncomeType.salary, 4000, DateTime(2026, 9, 1)),
];

DashboardState ready({
  List<IncomeEntity>? incomes0,
  List<SpendingEntity>? spendings0,
  DashboardStatus status = DashboardStatus.ready,
  String? loadError,
}) => DashboardState(
  status: status,
  user: const UserEntity(id: 'u-1', firstName: 'Demo'),
  incomes: incomes0 ?? incomes,
  spendings: spendings0 ?? spendings,
  loadError: loadError,
);

/// The label of the ChangeText found by [change].
String spokenChange(WidgetTester tester, Finder change) =>
    tester
        .widget<Semantics>(
          find.descendant(of: change, matching: find.byType(Semantics)).first,
        )
        .properties
        .label!;

void main() {
  late MockDashboardBloc bloc;

  setUpAll(() => registerFallbackValue(const DashboardRefreshed()));
  setUp(() => bloc = MockDashboardBloc());

  Future<void> pump(WidgetTester tester, DashboardState state) async {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    when(() => bloc.state).thenReturn(state);
    await tester.pumpApp(
      StatisticsScreen(clock: () => today),
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
    await tester.pumpAndSettle();
  }

  /// Scrolls the (lazily built) list until [finder] is on screen.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  String label(WidgetTester tester) =>
      tester
          .widget<Text>(
            find.byKey(
              const ValueKey('stats-period-label'),
              skipOffstage: false,
            ),
          )
          .data!;

  List<double> bars(WidgetTester tester) => [
    for (final g
        in tester
            .widget<BarChart>(find.byKey(const ValueKey('expense-chart')))
            .data
            .barGroups)
      g.barRods.single.toY,
  ];

  bool nextEnabled(WidgetTester tester) =>
      tester
          .widget<SkyIconButton>(find.byKey(const ValueKey('stats-next')))
          .onPressed !=
      null;

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await reveal(tester, finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// The text of the [Text] keyed [key], or of the first [Text] inside it.
  String textOf(WidgetTester tester, String key) =>
      tester
          .widget<Text>(
            find
                .descendant(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(Text),
                  matchRoot: true,
                )
                .first,
          )
          .data!;

  /// What a screen reader gets for the change keyed [key].
  String spoken(WidgetTester tester, String key) =>
      spokenChange(tester, find.byKey(ValueKey(key)));

  testWidgets('starts on this month, with next disabled', (tester) async {
    await pump(tester, ready());
    expect(label(tester), 'October 2026');
    expect(nextEnabled(tester), isFalse);
    // Monday-based weeks clipped to October: 1-4, 5-11, 12-18, 19-25, 26-31.
    expect(bars(tester), [0, 600, 400, 0, 0]);
    expect(textOf(tester, 'stats-income'), '6,750');
    expect(textOf(tester, 'stats-spending'), '1,000');
    expect(textOf(tester, 'stats-net'), '+5,750');
  });

  testWidgets('sections come in order: the figures, Spending by week, By '
      'category, Income sources, Rates', (tester) async {
    await pump(tester, ready());
    final titles = [
      'Net',
      'Spending by week',
      'By category',
      'Income sources',
      'Rates',
    ];
    final ys = <double>[];
    for (final t in titles) {
      await reveal(tester, find.text(t));
      // Positions in the scroll content, not on screen.
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      ys.add(tester.getTopLeft(find.text(t)).dy + scrollable.position.pixels);
    }
    expect(ys, orderedEquals([...ys]..sort()));
    // Strictly: each section is below the one before.
    expect(ys.toSet(), hasLength(titles.length));
  });

  testWidgets('the stepper moves back and forth and changes the data', (
    tester,
  ) async {
    await pump(tester, ready());
    await tapKey(tester, 'stats-prev');
    expect(label(tester), 'September 2026');
    expect(nextEnabled(tester), isTrue);
    expect(bars(tester).reduce((a, b) => a + b), 500);
    expect(textOf(tester, 'stats-spending'), '500');

    await tapKey(tester, 'stats-next');
    expect(label(tester), 'October 2026');
    expect(nextEnabled(tester), isFalse);
    expect(textOf(tester, 'stats-spending'), '1,000');
  });

  testWidgets('the period picker switches to week and year buckets', (
    tester,
  ) async {
    await pump(tester, ready());
    await tapKey(tester, 'stats-period-week');
    expect(label(tester), '12 - 18 Oct 2026');
    expect(bars(tester), [300, 0, 0, 0, 0, 0, 100]);
    expect(textOf(tester, 'stats-spending'), '400');
    expect(find.text('Spending by day'), findsOneWidget);
    expect(textOf(tester, 'chart-label-0'), 'Mon');

    await tapKey(tester, 'stats-period-year');
    expect(label(tester), '2026');
    final year = bars(tester);
    expect(year, hasLength(12));
    expect(year[8], 500); // September
    expect(year[9], 1000); // October
    expect(nextEnabled(tester), isFalse);
    expect(find.text('Spending by month'), findsOneWidget);
  });

  testWidgets('a month\'s bars are labelled with their days', (tester) async {
    await pump(tester, ready());
    expect(
      [for (var i = 0; i < 5; i++) textOf(tester, 'chart-label-$i')],
      ['1-4', '5-11', '12-18', '19-25', '26-31'],
    );
  });

  testWidgets('the segmented control is the only period picker', (
    tester,
  ) async {
    await pump(tester, ready());
    expect(find.byKey(const ValueKey('expense-chart-kind')), findsNothing);
  });

  testWidgets('the stepper stops at the oldest entry\'s period', (
    tester,
  ) async {
    await pump(tester, ready());
    bool prevEnabled() =>
        tester
            .widget<SkyIconButton>(find.byKey(const ValueKey('stats-prev')))
            .onPressed !=
        null;
    expect(prevEnabled(), isTrue);
    await tapKey(tester, 'stats-prev');
    // The oldest entry is on 1 Sep 2026.
    expect(label(tester), 'September 2026');
    expect(prevEnabled(), isFalse);
  });

  testWidgets('"Back to this month" returns from a past period', (
    tester,
  ) async {
    await pump(tester, ready());
    expect(find.byKey(const ValueKey('stats-current')), findsNothing);
    await tapKey(tester, 'stats-prev');
    await tapKey(tester, 'stats-period-week');
    expect(label(tester), '31 Aug - 6 Sep 2026');
    expect(find.text('This week'), findsOneWidget);
    expect(find.bySemanticsLabel('Back to this week'), findsOneWidget);
    await tapKey(tester, 'stats-current');
    expect(label(tester), '12 - 18 Oct 2026');
    expect(find.byKey(const ValueKey('stats-current')), findsNothing);
  });

  testWidgets('an open tab follows today into a new month, unless stepped '
      'away', (tester) async {
    var now = DateTime(2026, 10, 31, 23, 59, 30);
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    when(() => bloc.state).thenReturn(ready());
    await tester.pumpApp(
      StatisticsScreen(clock: () => now),
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
    await tester.pumpAndSettle();
    expect(label(tester), 'October 2026');

    now = DateTime(2026, 11, 1, 0, 0, 30);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(label(tester), 'November 2026');

    // A period the user stepped to stays put.
    await tapKey(tester, 'stats-prev');
    await tapKey(tester, 'stats-prev');
    expect(label(tester), 'September 2026');
    now = DateTime(2026, 12, 1, 0, 0, 30);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(label(tester), 'September 2026');
  });

  testWidgets('a request from another tab opens the current week', (
    tester,
  ) async {
    final request = StatisticsPeriodRequest()..request(StatsPeriodKind.week);
    addTearDown(request.dispose);
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    when(() => bloc.state).thenReturn(ready());
    await tester.pumpApp(
      StatisticsPeriodScope(
        request: request,
        child: StatisticsScreen(clock: () => today),
      ),
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
    await tester.pumpAndSettle();
    // Taken when the tab was built.
    expect(label(tester), '12 - 18 Oct 2026');

    // A later request also resets a stepped-away period.
    await tapKey(tester, 'stats-period-month');
    await tapKey(tester, 'stats-prev');
    expect(label(tester), 'September 2026');
    request.request(StatsPeriodKind.week);
    await tester.pumpAndSettle();
    expect(label(tester), '12 - 18 Oct 2026');
  });

  testWidgets('switching kind on a past period keeps its start', (
    tester,
  ) async {
    await pump(tester, ready());
    await tapKey(tester, 'stats-prev');
    await tapKey(tester, 'stats-period-week');
    // 1 Sep 2026 is a Tuesday.
    expect(label(tester), '31 Aug - 6 Sep 2026');
  });

  testWidgets('an empty period shows the empty state', (tester) async {
    await pump(
      tester,
      ready(
        incomes0: [
          ...incomes,
          earned('i-old', IncomeType.salary, 100, DateTime(2026, 6, 1)),
        ],
      ),
    );
    await tapKey(tester, 'stats-prev');
    await tapKey(tester, 'stats-prev');
    expect(label(tester), 'August 2026');
    expect(find.byKey(const ValueKey('stats-empty')), findsOneWidget);
    expect(find.text('Nothing in August 2026'), findsOneWidget);
    expect(find.byKey(const ValueKey('expense-chart')), findsNothing);
  });

  testWidgets('no entries at all shows the empty state', (tester) async {
    await pump(tester, ready(incomes0: const [], spendings0: const []));
    expect(find.byKey(const ValueKey('stats-empty')), findsOneWidget);
  });

  testWidgets('the donut shows each category with its percent', (tester) async {
    await pump(tester, ready());
    final donut = tester.widget<PieChart>(
      find.byKey(const ValueKey('spending-donut')),
    );
    expect([for (final s in donut.data.sections) s.value], [600, 300, 100]);
    expect(textOf(tester, 'category-percent-food'), '60%');
    expect(textOf(tester, 'category-percent-shopping'), '30%');
    expect(textOf(tester, 'category-percent-transportation'), '10%');
    expect(textOf(tester, 'breakdown-total'), '1,000');
  });

  testWidgets('income sources show the top 3 and "+1 more"', (tester) async {
    await pump(tester, ready());
    await reveal(tester, find.byKey(const ValueKey('incomes-more')));
    expect(textOf(tester, 'incomes-total'), 'Rs. 6,750');
    for (final type in ['salary', 'freelance', 'business']) {
      expect(find.byKey(ValueKey('income-source-$type')), findsOneWidget);
    }
    expect(
      find.byKey(const ValueKey('income-source-pocketMoney')),
      findsNothing,
    );
    expect(textOf(tester, 'incomes-more'), '+1 more, Rs. 250 (3.7%)');
    // 5000 of 6750 = 74.1 %.
    expect(textOf(tester, 'income-source-percent-salary'), '74.1%');
  });

  testWidgets('the running month compares with the same days of September', (
    tester,
  ) async {
    await pump(tester, ready());
    Finder inCard(String card, String key) => find.descendant(
      of: find.byKey(ValueKey(card)),
      matching: find.byKey(ValueKey(key)),
    );
    String text(Finder f) =>
        tester
            .widget<Text>(
              find
                  .descendant(
                    of: f,
                    matching: find.byType(Text),
                    matchRoot: true,
                  )
                  .first,
            )
            .data!;
    // The days compared with are written once, and spoken with each change.
    expect(textOf(tester, 'stats-compared'), 'vs 1 - 18 Sep 2026');
    expect(textOf(tester, 'stats-spending-change'), '100%');
    expect(
      spoken(tester, 'stats-spending-change'),
      'Up 100% vs 1 - 18 Sep 2026',
    );
    // Net as an amount: 5,750 against 3,500.
    expect(textOf(tester, 'stats-net-change'), '2,250');
    expect(spoken(tester, 'stats-net-change'), 'Up 2,250 vs 1 - 18 Sep 2026');
    await reveal(tester, find.byKey(const ValueKey('stats-rate-savings')));

    expect(text(inCard('stats-rate-largest', 'rate-value')), 'Rs. 600');
    expect(
      text(inCard('stats-rate-largest', 'rate-previous')),
      '1 - 18 Sep 2026: Rs. 500',
    );
    expect(
      spokenChange(tester, inCard('stats-rate-largest', 'rate-change')),
      'Up 20% vs 1 - 18 Sep 2026',
    );
    expect(text(inCard('stats-rate-smallest', 'rate-value')), 'Rs. 100');
    expect(
      spokenChange(tester, inCard('stats-rate-smallest', 'rate-change')),
      'Down 80% vs 1 - 18 Sep 2026',
    );
    // 5750 / 6750 = 85.2 %, against 3500 / 4000 = 87.5 %.
    expect(text(inCard('stats-rate-savings', 'rate-value')), '85.2%');
    expect(
      spokenChange(tester, inCard('stats-rate-savings', 'rate-change')),
      'Down 2.3 pts vs 1 - 18 Sep 2026',
    );
  });

  testWidgets('a past month compares with all of the month before', (
    tester,
  ) async {
    await pump(
      tester,
      ready(
        spendings0: [
          ...spendings,
          spent('s-aug', SpendingCategory.food, 250, DateTime(2026, 8, 30)),
        ],
      ),
    );
    await tapKey(tester, 'stats-prev');
    expect(textOf(tester, 'stats-compared'), 'vs previous month');
    expect(
      spoken(tester, 'stats-spending-change'),
      'Up 100% vs previous month',
    );
  });

  testWidgets('no spending now but some before shows no change row', (
    tester,
  ) async {
    await pump(
      tester,
      ready(spendings0: [spendings.last]), // only September's 500
    );
    final largest = find.byKey(const ValueKey('stats-rate-largest'));
    await reveal(tester, largest);
    expect(
      find.descendant(
        of: largest,
        matching: find.text('1 - 18 Sep 2026: Rs. 500'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: largest,
        matching: find.byKey(const ValueKey('rate-change')),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: largest, matching: find.textContaining('to compare')),
      findsNothing,
    );
  });

  testWidgets('a month with nothing before it says so', (tester) async {
    await pump(tester, ready());
    await tapKey(tester, 'stats-prev');
    // Once, not under each figure.
    expect(find.byType(ChangeText), findsNothing);
    expect(
      textOf(tester, 'stats-compared'),
      'Nothing in the previous month to compare with',
    );
    await reveal(tester, find.byKey(const ValueKey('stats-rate-largest')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('stats-rate-largest')),
        matching: find.text('No expenses in the previous month'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a figure with nothing before it says so on its own', (
    tester,
  ) async {
    // September has income but no spending.
    await pump(tester, ready(spendings0: spendings.take(3).toList()));
    expect(textOf(tester, 'stats-compared'), 'vs 1 - 18 Sep 2026');
    expect(textOf(tester, 'stats-spending-change'), '–');
    expect(
      spoken(tester, 'stats-spending-change'),
      'No spending for 1 - 18 Sep 2026 to compare with',
    );
    expect(
      spoken(tester, 'stats-income-change'),
      'Up 68.8% vs 1 - 18 Sep 2026',
    );
  });

  testWidgets('shows a spinner before the first load', (tester) async {
    when(
      () => bloc.state,
    ).thenReturn(const DashboardState(status: DashboardStatus.loading));
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpApp(
      StatisticsScreen(clock: () => today),
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    verifyNever(() => bloc.add(any()));
  });

  testWidgets('a failed first load shows Retry, which refreshes', (
    tester,
  ) async {
    await pump(
      tester,
      const DashboardState(
        status: DashboardStatus.failure,
        loadError: 'Offline',
      ),
    );
    expect(find.text('Offline'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    verify(() => bloc.add(const DashboardRefreshed())).called(1);
  });

  testWidgets('a failed refresh keeps the data and shows Retry inline', (
    tester,
  ) async {
    await pump(
      tester,
      ready(status: DashboardStatus.failure, loadError: 'Offline'),
    );
    expect(find.byType(ErrorRetry), findsOneWidget);
    expect(textOf(tester, 'stats-income'), '6,750');
  });

  testWidgets('pull-to-refresh sends DashboardRefreshed', (tester) async {
    final controller = StreamController<DashboardState>.broadcast();
    addTearDown(controller.close);
    final initial = ready();
    whenListen(bloc, controller.stream, initialState: initial);
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpApp(
      StatisticsScreen(clock: () => today),
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
    await tester.pumpAndSettle();

    await tester.dragFrom(
      tester.getCenter(find.text('Statistics')),
      const Offset(0, 400),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    verify(() => bloc.add(const DashboardRefreshed())).called(1);

    controller.add(initial.copyWith(status: DashboardStatus.loading));
    controller.add(initial);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing overflows on a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    when(() => bloc.state).thenReturn(ready());
    await tester.pumpApp(
      StatisticsScreen(clock: () => today),
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
    await tester.pumpAndSettle();
    await tapKey(tester, 'stats-prev');
    expect(find.byKey(const ValueKey('stats-current')), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('stats-rate-savings')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long amount in another currency still fits', (tester) async {
    await pump(
      tester,
      DashboardState(
        status: DashboardStatus.ready,
        user: const UserEntity(id: 'u-1', currency: 'SAR'),
        incomes: [
          earned(
            'i-9',
            IncomeType.salary,
            987654321098.55,
            DateTime(2026, 10, 2),
          ),
        ],
        spendings: [
          spent(
            's-9',
            SpendingCategory.other,
            123456789012.34,
            DateTime(2026, 10, 3),
          ),
        ],
      ),
    );
    expect(textOf(tester, 'stats-income'), '987,654,321,098.55');
    expect(tester.takeException(), isNull);
  });
}
