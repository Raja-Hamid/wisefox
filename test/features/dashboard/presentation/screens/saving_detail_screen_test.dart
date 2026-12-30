import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/cubit/contributions_cubit.dart';
import 'package:wisefox/features/dashboard/presentation/screens/saving_detail_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/contribution_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';

import '../../../../helpers/pump_app.dart';
import '../savings_test_helpers.dart';

void main() {
  final now = DateTime(2026, 10, 18, 12);
  final goal = SavingEntity(
    id: 'g-1',
    category: SavingsCategory.vehicle,
    description: 'Car fund',
    totalAmount: 5000,
    savedAmount: 1250,
    // 181 days out: 6 months.
    deadline: DateTime(2027, 4, 17),
  );
  final ready = DashboardState(
    status: DashboardStatus.ready,
    user: const UserEntity(id: 'u-1'),
    savings: [goal],
  );
  final history = [
    SavingContributionEntity(
      id: 'c-2',
      savingId: 'g-1',
      amount: -250,
      date: DateTime(2026, 10, 17, 9),
    ),
    SavingContributionEntity(
      id: 'c-1',
      savingId: 'g-1',
      amount: 1500,
      date: DateTime(2026, 9, 1),
      note: 'Bonus',
    ),
  ];

  late MockDashboardBloc bloc;
  late MockFetchContributionsUseCase fetch;
  late StreamController<DashboardState> states;

  setUpAll(() => registerFallbackValue(const DashboardRefreshed()));

  setUp(() {
    bloc = MockDashboardBloc();
    fetch = MockFetchContributionsUseCase();
    states = StreamController<DashboardState>();
    whenListen(bloc, states.stream, initialState: ready);
    when(() => fetch(any())).thenAnswer((_) async => Right(history));
  });
  // Not awaited: a controller nobody listened to never reports done.
  tearDown(() => unawaited(states.close()));

  /// Pumps a root page that pushes the detail screen (so popping is
  /// observable), then opens it.
  Future<void> pumpDetail(WidgetTester tester) async {
    usePhoneSurface(tester);
    await tester.pumpApp(
      OpenerPage(
        onOpen:
            (context) => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder:
                    (_) => BlocProvider<ContributionsCubit>(
                      create:
                          (_) => ContributionsCubit(
                            fetchContributionsUseCase: fetch,
                          )..load('g-1'),
                      child: SavingDetailScreen(
                        savingId: 'g-1',
                        clock: () => now,
                      ),
                    ),
              ),
            ),
      ),
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  List<DashboardEvent> sent() =>
      verify(() => bloc.add(captureAny())).captured.cast<DashboardEvent>();

  test('suggested per month spreads what is left over the months', () {
    expect(SavingDetailScreen.monthsLeft(DateTime(2027, 4, 17), now), 6);
    expect(
      SavingDetailScreen.suggestedPerMonth(3750, DateTime(2027, 4, 17), now),
      625,
    );
    // Due this month: all of it now.
    expect(
      SavingDetailScreen.suggestedPerMonth(100, DateTime(2026, 10, 25), now),
      100,
    );
    expect(
      SavingDetailScreen.suggestedPerMonth(100, DateTime(2026, 10, 1), now),
      isNull,
    );
    expect(
      SavingDetailScreen.suggestedPerMonth(0, DateTime(2027, 4, 17), now),
      isNull,
    );
  });

  testWidgets('shows progress, remaining, per month and the history', (
    tester,
  ) async {
    await pumpDetail(tester);
    expect(find.text('Car fund'), findsOneWidget);
    expect(find.text('Rs. 1,250'), findsOneWidget);
    expect(find.text('of Rs. 5,000 · 25%'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('saving-detail-remaining')),
        matching: find.text('Rs. 3,750'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('saving-detail-per-month')),
        matching: find.text('Rs. 625'),
      ),
      findsOneWidget,
    );
    expect(find.text('-Rs. 250'), findsOneWidget);
    expect(find.text('+Rs. 1,500'), findsOneWidget);
    expect(find.text('Bonus'), findsOneWidget);
    expect(find.text('Withdrawal'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    verify(() => fetch('g-1')).called(1);
  });

  testWidgets('an empty history shows the empty state', (tester) async {
    when(() => fetch(any())).thenAnswer((_) async => const Right([]));
    await pumpDetail(tester);
    expect(find.byKey(const ValueKey('contributions-empty')), findsOneWidget);
  });

  testWidgets('a failed history load shows Retry, which reloads', (
    tester,
  ) async {
    when(
      () => fetch(any()),
    ).thenAnswer((_) async => const Left(Failure('Offline')));
    await pumpDetail(tester);
    expect(find.byKey(const ValueKey('contributions-error')), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    when(() => fetch(any())).thenAnswer((_) async => Right(history));
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Bonus'), findsOneWidget);
  });

  testWidgets('Add money sends SavingContributed with a positive amount', (
    tester,
  ) async {
    await pumpDetail(tester);
    await tester.tap(find.byKey(const ValueKey('saving-add-money')));
    await tester.pumpAndSettle();
    expect(find.byType(ContributionSheet), findsOneWidget);
    expect(find.text('Left to reach the goal: Rs. 3,750'), findsOneWidget);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '500');
    await tester.enterText(fieldTitled('Note (optional)'), 'Salary');
    await tester.tap(find.byKey(const ValueKey('contribution-save')));
    await tester.pumpAndSettle();

    final event = sent().single as SavingContributed;
    expect(event.savingId, 'g-1');
    expect(event.amount, 500);
    expect(event.note, 'Salary');
  });

  testWidgets('Withdraw sends a negative amount, capped at the saved amount', (
    tester,
  ) async {
    await pumpDetail(tester);
    await tester.tap(find.byKey(const ValueKey('saving-withdraw')));
    await tester.pumpAndSettle();
    expect(find.text('Available: Rs. 1,250'), findsOneWidget);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '1300');
    await tester.tap(find.byKey(const ValueKey('contribution-save')));
    await tester.pumpAndSettle();
    expect(find.text('You can withdraw at most Rs. 1,250'), findsOneWidget);
    verifyNever(() => bloc.add(any()));

    await tester.enterText(fieldTitled('Amount (Rs.)'), '200');
    await tester.tap(find.byKey(const ValueKey('contribution-save')));
    await tester.pumpAndSettle();
    final event = sent().single as SavingContributed;
    expect(event.amount, -200);
    expect(event.note, isNull);
  });

  testWidgets('a contribution to this goal refreshes the history and the '
      'numbers', (tester) async {
    await pumpDetail(tester);
    verify(() => fetch('g-1')).called(1);
    final updated = goal.copyWith(savedAmount: 1750);
    states.add(
      ready.copyWith(
        savings: [updated],
        action:
            () => const DashboardAction(
              id: 1,
              kind: DashboardActionKind.contributed,
              scope: DashboardActionScope.contribution,
              message: 'Amount added',
            ),
      ),
    );
    await tester.pumpAndSettle();
    verify(() => fetch('g-1')).called(1);
    expect(find.text('Rs. 1,750'), findsOneWidget);
    expect(find.text('of Rs. 5,000 · 35%'), findsOneWidget);
  });

  testWidgets('Edit opens the sheet prefilled and sends Update', (
    tester,
  ) async {
    await pumpDetail(tester);
    await tester.tap(find.byKey(const ValueKey('saving-edit')));
    await tester.pumpAndSettle();
    expect(find.byType(SavingsBottomSheet), findsOneWidget);
    expect(find.text('Edit Saving'), findsOneWidget);
    await tester.enterText(fieldTitled('Description'), 'New car');
    await tester.tap(find.byKey(const ValueKey('savings-sheet-save')));
    await tester.pumpAndSettle();
    expect(
      sent().single,
      UpdateSavingRequested(entity: goal.copyWith(description: 'New car')),
    );
  });

  testWidgets('Delete asks first, sends Delete, and pops once the goal is '
      'gone', (tester) async {
    await pumpDetail(tester);
    await tester.tap(find.byKey(const ValueKey('saving-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Delete goal?'), findsOneWidget);
    await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
    await tester.pumpAndSettle();
    expect(sent().single, const DeleteSavingRequested(id: 'g-1'));
    // Still open until the delete lands.
    expect(find.byType(SavingDetailScreen), findsOneWidget);

    states.add(ready.copyWith(savings: const []));
    await tester.pumpAndSettle();
    expect(find.byType(SavingDetailScreen), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('cancelling the delete confirmation sends nothing', (
    tester,
  ) async {
    await pumpDetail(tester);
    await tester.tap(find.byKey(const ValueKey('saving-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => bloc.add(any()));
    expect(find.byType(SavingDetailScreen), findsOneWidget);
  });

  testWidgets('a completed goal disables Add money', (tester) async {
    whenListen(
      bloc,
      states.stream,
      initialState: ready.copyWith(savings: [goal.copyWith(savedAmount: 5000)]),
    );
    await pumpDetail(tester);
    expect(find.text('Goal reached'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('saving-add-money')));
    await tester.pumpAndSettle();
    expect(find.byType(ContributionSheet), findsNothing);
  });

  test('what is left is rounded to cents', () {
    // 150.7 - 100.5 is 50.19999999999999 as a double.
    SavingEntity of(double total, double saved) =>
        goal.copyWith(totalAmount: total, savedAmount: saved);
    expect(SavingDetailScreen.remainingOf(of(150.7, 100.5)), 50.2);
    expect(SavingDetailScreen.remainingOf(of(1000.3, 1000.1)), 0.2);
    expect(SavingDetailScreen.remainingOf(of(100, 100)), 0);
    expect(SavingDetailScreen.remainingOf(of(100, 120)), 0);
  });

  testWidgets('Add money accepts the exact remainder despite float error', (
    tester,
  ) async {
    final odd = goal.copyWith(totalAmount: 150.7, savedAmount: 100.5);
    final oddStates = StreamController<DashboardState>();
    addTearDown(() => unawaited(oddStates.close()));
    whenListen(
      bloc,
      oddStates.stream,
      initialState: ready.copyWith(savings: [odd]),
    );
    await pumpDetail(tester);
    await tester.tap(find.byKey(const ValueKey('saving-add-money')));
    await tester.pumpAndSettle();
    expect(find.text('Left to reach the goal: Rs. 50.20'), findsOneWidget);
    await tester.enterText(fieldTitled('Amount (Rs.)'), '50.20');
    await tester.tap(find.byKey(const ValueKey('contribution-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('is left to reach the goal'), findsNothing);
    expect((sent().single as SavingContributed).amount, 50.2);
  });

  testWidgets('history amounts sit at the right edge of their row', (
    tester,
  ) async {
    await pumpDetail(tester);
    for (final amount in ['+Rs. 1,500', '-Rs. 250']) {
      final text = tester.getRect(find.text(amount));
      final row = tester.getRect(
        find.ancestor(of: find.text(amount), matching: find.byType(Row)).first,
      );
      expect(text.right, moreOrLessEquals(row.right, epsilon: 0.5));
    }
  });
}
