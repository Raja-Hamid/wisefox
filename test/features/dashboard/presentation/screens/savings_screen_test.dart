import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart' show LinearProgressIndicator;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/cubit/contributions_cubit.dart';
import 'package:wisefox/features/dashboard/presentation/screens/saving_detail_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/savings_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';

import '../../../../helpers/pump_app.dart';
import '../savings_test_helpers.dart';

void main() {
  final now = DateTime(2026, 10, 18, 12);
  SavingEntity goal(
    String id, {
    required double saved,
    required double total,
    required DateTime deadline,
  }) => SavingEntity(
    id: id,
    category: SavingsCategory.other,
    description: 'Goal $id',
    totalAmount: total,
    savedAmount: saved,
    deadline: deadline,
  );

  final late = goal(
    'late',
    saved: 100,
    total: 1000,
    deadline: DateTime(2027, 6, 1),
  );
  final soon = goal(
    'soon',
    saved: 400,
    total: 2000,
    deadline: DateTime(2026, 12, 1),
  );
  final done = goal(
    'done',
    saved: 3000,
    total: 3000,
    deadline: DateTime(2026, 11, 1),
  );

  late MockDashboardBloc bloc;
  late MockFetchContributionsUseCase fetch;

  setUpAll(() => registerFallbackValue(const DashboardRefreshed()));
  setUp(() {
    bloc = MockDashboardBloc();
    fetch = MockFetchContributionsUseCase();
    when(() => fetch(any())).thenAnswer((_) async => const Right([]));
  });

  Future<void> pump(WidgetTester tester, DashboardState state) {
    usePhoneSurface(tester);
    when(() => bloc.state).thenReturn(state);
    return tester.pumpApp(
      SavingsScreen(
        clock: () => now,
        createContributionsCubit:
            () => ContributionsCubit(fetchContributionsUseCase: fetch),
      ),
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
  }

  DashboardState withGoals(List<SavingEntity> goals) => DashboardState(
    status: DashboardStatus.ready,
    user: const UserEntity(id: 'u-1'),
    savings: goals,
  );

  test('overall progress is safe with no goals or zero totals', () {
    expect(SavingsScreen.overallProgress(const []), 0);
    expect(SavingsScreen.overallProgress([late, soon]), 500 / 3000);
  });

  testWidgets('the header shows total saved of the total across N goals', (
    tester,
  ) async {
    await pump(tester, withGoals([soon, done, late]));
    expect(find.byKey(const ValueKey('savings-total-saved')), findsOneWidget);
    expect(find.text('Rs. 3,500'), findsOneWidget);
    expect(find.text('of Rs. 6,000 across 3 goals'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('savings-overall-progress')),
    );
    expect(bar.value, closeTo(3500 / 6000, 1e-9));
  });

  testWidgets('active goals by deadline, then a Completed section', (
    tester,
  ) async {
    await pump(tester, withGoals([soon, done, late]));
    expect(find.text('My Active Savings'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('savings-completed-title')),
      findsOneWidget,
    );
    final soonY = tester.getTopLeft(find.text('Goal soon')).dy;
    final lateY = tester.getTopLeft(find.text('Goal late')).dy;
    expect(soonY, lessThan(lateY));
    await tester.scrollUntilVisible(find.text('Goal done'), 200);
    final completedY =
        tester
            .getTopLeft(find.byKey(const ValueKey('savings-completed-title')))
            .dy;
    expect(
      tester.getTopLeft(find.text('Goal done')).dy,
      greaterThan(completedY),
    );
    expect(find.text('Completed'), findsNWidgets(2)); // title + badge
  });

  testWidgets('no goals shows the empty state, whose action opens the sheet', (
    tester,
  ) async {
    await pump(tester, withGoals(const []));
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('of Rs. 0 across 0 goals'), findsOneWidget);
    await tester.tap(find.text('Add a goal'));
    await tester.pumpAndSettle();
    expect(find.byType(SavingsBottomSheet), findsOneWidget);
  });

  testWidgets('adding a goal sends AddSavingRequested', (tester) async {
    await pump(tester, withGoals([soon]));
    await tester.tap(find.byKey(const ValueKey('savings-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('savings-category-vehicle')));
    await tester.enterText(fieldTitled('Description'), 'Bike');
    await tester.enterText(fieldTitled('Total Amount (Rs.)'), '800');
    await tester.tap(find.byKey(const ValueKey('savings-sheet-save')));
    await tester.pumpAndSettle();
    final event =
        verify(() => bloc.add(captureAny())).captured.single
            as AddSavingRequested;
    expect(event.entity.description, 'Bike');
    expect(event.entity.totalAmount, 800);
    expect(event.entity.savedAmount, 0);
    expect(event.entity.deadline.isAfter(DateTime.now()), isTrue);
  });

  testWidgets('tapping a goal opens its detail screen', (tester) async {
    whenListen(
      bloc,
      const Stream<DashboardState>.empty(),
      initialState: withGoals([soon]),
    );
    await pump(tester, withGoals([soon]));
    await tester.tap(find.text('Goal soon'));
    await tester.pumpAndSettle();
    expect(find.byType(SavingDetailScreen), findsOneWidget);
    verify(() => fetch('soon')).called(1);
  });

  testWidgets('pull to refresh sends DashboardRefreshed', (tester) async {
    final states = StreamController<DashboardState>.broadcast();
    addTearDown(states.close);
    whenListen(bloc, states.stream, initialState: withGoals([soon]));
    await pump(tester, withGoals([soon]));
    await tester.fling(find.text('Goal soon'), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    verify(() => bloc.add(const DashboardRefreshed())).called(1);
    // The fetch finishing ends the refresh.
    states.add(withGoals([soon, late]));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoActivityIndicator), findsNothing);
  });
}
