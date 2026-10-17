import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/income_card_preview.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';

import '../../../../helpers/pump_app.dart';

class MockDashboardBloc extends MockBloc<DashboardEvent, DashboardState>
    implements DashboardBloc {}

class MockProfileBloc extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

/// 10:30 on 15 Mar 2026, local time.
final DateTime morning = DateTime(2026, 3, 15, 10, 30);
final DateTime night = DateTime(2026, 3, 15, 22, 15);

/// Home's tests. Home no longer renders the ExpenseChart placeholder, so
/// any RenderFlex overflow fails the test.
void testHome(String description, WidgetTesterCallback body) =>
    testWidgets(description, body);

void main() {
  late MockDashboardBloc bloc;
  late MockProfileBloc profileBloc;

  setUpAll(() => registerFallbackValue(const DashboardRefreshed()));
  setUp(() {
    bloc = MockDashboardBloc();
    profileBloc = MockProfileBloc();
    when(() => profileBloc.state).thenReturn(const ProfileState());
  });

  Future<void> pump(WidgetTester tester, {DateTime? now}) {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final at = now ?? morning;
    return tester.pumpApp(
      HomeScreen(clock: () => at),
      blocs: [
        BlocProvider<DashboardBloc>.value(value: bloc),
        BlocProvider<ProfileBloc>.value(value: profileBloc),
      ],
    );
  }

  DashboardState ready({
    UserEntity user = const UserEntity(id: 'u-1', firstName: 'Ayesha'),
    List<IncomeEntity> incomes = const [],
    List<SpendingEntity> spendings = const [],
    List<SavingEntity> savings = const [],
    DashboardStatus status = DashboardStatus.ready,
    String? loadError,
    DashboardAction? action,
  }) => DashboardState(
    status: status,
    user: user,
    incomes: incomes,
    spendings: spendings,
    savings: savings,
    loadError: loadError,
    action: action,
  );

  testHome('an empty first name shows ? and Welcome without crashing', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(ready(user: const UserEntity(id: 'u')));
    await pump(tester);
    expect(find.byType(UserAvatar), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Total Balance'), findsOneWidget);
  });

  testHome('a name shows its initial and full name', (tester) async {
    when(() => bloc.state).thenReturn(
      ready(user: const UserEntity(firstName: 'ayesha', lastName: 'Khan')),
    );
    await pump(tester);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('ayesha Khan'), findsOneWidget);
  });

  group('errors', () {
    testHome('a failed first fetch shows inline Retry, not a dialog', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(
        const DashboardState(
          status: DashboardStatus.failure,
          loadError: 'Offline',
        ),
      );
      await pump(tester);
      expect(find.byType(ErrorRetry), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const DashboardRefreshed())).called(1);
    });

    testHome('a failed refresh keeps the data and shows Retry above it', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(
        ready(status: DashboardStatus.failure, loadError: 'Timed out'),
      );
      await pump(tester);
      expect(find.text('Timed out'), findsOneWidget);
      expect(find.text('Total Balance'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const DashboardRefreshed())).called(1);
    });

    testHome('the first fetch shows a spinner and sends nothing', (
      tester,
    ) async {
      when(
        () => bloc.state,
      ).thenReturn(const DashboardState(status: DashboardStatus.loading));
      await pump(tester);
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });
  });

  testHome('a savings action does not flash a spinner or drop content', (
    tester,
  ) async {
    final controller = StreamController<DashboardState>();
    addTearDown(controller.close);
    final initial = ready();
    whenListen(bloc, controller.stream, initialState: initial);
    await pump(tester);

    const pending = DashboardAction(
      id: 1,
      kind: DashboardActionKind.pending,
      scope: DashboardActionScope.saving,
      message: 'Saving...',
    );
    controller.add(initial.copyWith(action: () => pending));
    await tester.pump();
    expect(find.byType(CupertinoActivityIndicator), findsNothing);
    expect(find.text('Total Balance'), findsOneWidget);

    controller.add(
      initial.copyWith(
        savings: [
          SavingEntity(
            id: 's-1',
            category: SavingsCategory.vehicle,
            description: 'Car',
            totalAmount: 1000,
            savedAmount: 300,
            deadline: DateTime(2027),
          ),
        ],
        action:
            () => const DashboardAction(
              id: 2,
              kind: DashboardActionKind.contributed,
              scope: DashboardActionScope.contribution,
              message: 'Added',
            ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(CupertinoActivityIndicator), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('home-total-saved'))).data,
      'Rs. 300',
    );
  });

  testHome('only the parts whose data changed rebuild', (tester) async {
    final controller = StreamController<DashboardState>();
    addTearDown(controller.close);
    final initial = ready(
      incomes: [
        IncomeEntity(
          id: 'i-1',
          type: IncomeType.salary,
          amount: 100,
          date: morning,
        ),
      ],
    );
    whenListen(bloc, controller.stream, initialState: initial);
    await pump(tester);

    final card = find.byKey(const ValueKey('home-income-i-1'));
    final saved = find.byKey(const ValueKey('home-total-saved'));
    final cardBefore = tester.widget(card);
    final savedBefore = tester.widget(saved);

    // An action alone rebuilds nothing.
    controller.add(
      initial.copyWith(
        action:
            () => const DashboardAction(
              id: 1,
              kind: DashboardActionKind.pending,
              scope: DashboardActionScope.saving,
              message: 'Saving...',
            ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(identical(tester.widget(card), cardBefore), isTrue);
    expect(identical(tester.widget(saved), savedBefore), isTrue);

    // A savings change rebuilds the balance card but not the carousel.
    controller.add(
      initial.copyWith(
        savings: [
          SavingEntity(
            id: 's-1',
            category: SavingsCategory.other,
            description: 'Rainy day',
            totalAmount: 100,
            savedAmount: 40,
            deadline: DateTime(2027),
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(identical(tester.widget(card), cardBefore), isTrue);
    expect(tester.widget<Text>(saved).data, 'Rs. 40');
  });

  testHome('balance card: all-time balance, this month, total saved', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(
      ready(
        user: const UserEntity(firstName: 'A', currency: 'USD'),
        incomes: [
          IncomeEntity(
            id: 'i-1',
            type: IncomeType.salary,
            amount: 1000,
            date: DateTime(2026, 3, 2),
          ),
          IncomeEntity(
            id: 'i-2',
            type: IncomeType.business,
            amount: 500,
            date: DateTime(2026, 2, 20),
          ),
        ],
        spendings: [
          SpendingEntity(
            id: 'x-1',
            category: SpendingCategory.food,
            amount: 250.5,
            date: DateTime(2026, 3, 10),
          ),
          SpendingEntity(
            id: 'x-2',
            category: SpendingCategory.shopping,
            amount: 100,
            date: DateTime(2026, 1, 5),
          ),
        ],
        savings: [
          SavingEntity(
            id: 's-1',
            category: SavingsCategory.property,
            description: 'House',
            totalAmount: 10000,
            savedAmount: 1200,
            deadline: DateTime(2030),
          ),
        ],
      ),
    );
    await pump(tester);
    String textOf(String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).data!;
    expect(textOf('home-total-balance'), r'$1,149.50');
    expect(find.text('This month'), findsOneWidget);
    expect(textOf('home-month-income'), r'+$1,000');
    expect(textOf('home-month-spending'), r'-$250.50');
    expect(textOf('home-total-saved'), r'$1,200');
  });

  group('income carousel', () {
    testHome('shows the 5 most recent with relative times', (tester) async {
      final incomes = [
        for (var i = 0; i < 6; i++)
          IncomeEntity(
            id: 'i-$i',
            type: IncomeType.values[i % IncomeType.values.length],
            amount: 1000.0 * (i + 1),
            date: morning.subtract(Duration(days: i)),
          ),
      ];
      when(() => bloc.state).thenReturn(ready(incomes: incomes));
      await pump(tester);
      expect(find.byKey(const ValueKey('home-incomes-empty')), findsNothing);

      // Cards past the viewport are built lazily; count from the list.
      final list = find.byKey(const ValueKey('home-incomes'));
      final view = tester.widget<ListView>(list);
      expect(
        (view.childrenDelegate as SliverChildBuilderDelegate).childCount,
        5,
      );

      final first = tester.widget<IncomeCardPreview>(
        find.byKey(const ValueKey('home-income-i-0')),
      );
      expect(first.title, 'Salary');
      expect(first.amount, 'Rs. 1,000');
      expect(first.time, 'Just now');

      final second = tester.widget<IncomeCardPreview>(
        find.byKey(const ValueKey('home-income-i-1')),
      );
      expect(second.time, 'Yesterday');
      expect(second.amount, 'Rs. 2,000');

      await tester.drag(list, const Offset(-1200, 0));
      await tester.pumpAndSettle();
      final last = tester.widget<IncomeCardPreview>(
        find.byKey(const ValueKey('home-income-i-4')),
      );
      expect(last.time, '4 days ago');
      expect(find.byKey(const ValueKey('home-income-i-5')), findsNothing);
    });

    testHome('shows an empty state when there are no incomes', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester);
      expect(find.byKey(const ValueKey('home-incomes-empty')), findsOneWidget);
      expect(find.text('No incomes yet'), findsOneWidget);
      expect(find.byType(IncomeCardPreview), findsNothing);
    });
  });

  testHome('shows a chart placeholder instead of made-up figures', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(ready());
    await pump(tester);
    expect(
      find.byKey(const ValueKey('home-chart-placeholder')),
      findsOneWidget,
    );
    expect(find.text('Rs. 3,280.00'), findsNothing);
  });

  testHome('greeting and relative times follow the clock with no data '
      'change', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    var now = DateTime(2026, 3, 15, 11, 58);
    when(() => bloc.state).thenReturn(
      ready(
        incomes: [
          IncomeEntity(
            id: 'i-0',
            type: IncomeType.salary,
            amount: 10,
            date: DateTime(2026, 3, 15, 11, 58),
          ),
        ],
      ),
    );
    await tester.pumpApp(
      HomeScreen(clock: () => now),
      blocs: [
        BlocProvider<DashboardBloc>.value(value: bloc),
        BlocProvider<ProfileBloc>.value(value: profileBloc),
      ],
    );
    String timeText() =>
        tester
            .widget<IncomeCardPreview>(
              find.byKey(const ValueKey('home-income-i-0')),
            )
            .time;
    expect(find.text('Good morning'), findsOneWidget);
    expect(timeText(), 'Just now');

    now = DateTime(2026, 3, 15, 12, 3);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Good afternoon'), findsOneWidget);
    expect(timeText(), '5m ago');

    // Coming back to the foreground refreshes at once.
    now = DateTime(2026, 3, 15, 19, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Good evening'), findsOneWidget);
    expect(find.byKey(const ValueKey('greeting-moon')), findsOneWidget);
    expect(timeText(), '7h ago');
  });

  group('greeting', () {
    testHome('daytime shows the sun', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester, now: morning);
      expect(find.text('Good morning'), findsOneWidget);
      expect(find.byKey(const ValueKey('greeting-sun')), findsOneWidget);
      expect(find.byKey(const ValueKey('greeting-moon')), findsNothing);
    });

    testHome('night shows the moon', (tester) async {
      when(() => bloc.state).thenReturn(ready());
      await pump(tester, now: night);
      expect(find.text('Good night'), findsOneWidget);
      expect(find.byKey(const ValueKey('greeting-moon')), findsOneWidget);
      expect(find.byKey(const ValueKey('greeting-sun')), findsNothing);
    });

    test('greetingFor and isDaytime boundaries', () {
      DateTime at(int h) => DateTime(2026, 1, 1, h);
      expect(greetingFor(at(4)), 'Good night');
      expect(greetingFor(at(5)), 'Good morning');
      expect(greetingFor(at(12)), 'Good afternoon');
      expect(greetingFor(at(17)), 'Good evening');
      expect(greetingFor(at(21)), 'Good night');
      expect(isDaytime(at(5)), isFalse);
      expect(isDaytime(at(6)), isTrue);
      expect(isDaytime(at(17)), isTrue);
      expect(isDaytime(at(18)), isFalse);
    });
  });

  testHome('tapping the avatar opens Profile', (tester) async {
    when(() => bloc.state).thenReturn(ready());
    await pump(tester);
    await tester.tap(find.byType(UserAvatar));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testHome('pull-to-refresh sends DashboardRefreshed', (tester) async {
    final controller = StreamController<DashboardState>.broadcast();
    addTearDown(controller.close);
    final initial = ready();
    whenListen(bloc, controller.stream, initialState: initial);
    await pump(tester);

    await tester.drag(find.text('Total Balance'), const Offset(0, 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    verify(() => bloc.add(const DashboardRefreshed())).called(1);

    controller.add(initial.copyWith(status: DashboardStatus.loading));
    controller.add(initial);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
