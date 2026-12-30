import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/bottom_nav_bar.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';

import '../../../../helpers/pump_app.dart';

class MockDashboardBloc extends MockBloc<DashboardEvent, DashboardState>
    implements DashboardBloc {}

class MockProfileBloc extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

final DateTime now = DateTime(2026, 3, 15, 10, 30);

final spendings = [
  SpendingEntity(
    id: 's-1',
    category: SpendingCategory.food,
    amount: 250,
    description: 'Coffee',
    date: DateTime(2026, 3, 15, 10, 25),
  ),
  SpendingEntity(
    id: 's-2',
    category: SpendingCategory.transportation,
    amount: 100,
    description: 'Uber',
    date: DateTime(2026, 3, 14, 9),
  ),
  SpendingEntity(
    id: 's-3',
    category: SpendingCategory.shopping,
    amount: 4000,
    description: 'Shoes',
    date: DateTime(2026, 3, 10),
  ),
  SpendingEntity(
    id: 's-4',
    category: SpendingCategory.entertainment,
    amount: 25,
    description: 'Netflix',
    date: DateTime(2026, 3, 1),
  ),
  SpendingEntity(
    id: 's-5',
    category: SpendingCategory.other,
    amount: 30,
    description: 'Stamps',
    date: DateTime(2026, 2, 20),
  ),
];

void main() {
  late MockDashboardBloc bloc;
  late MockProfileBloc profileBloc;

  setUpAll(() => registerFallbackValue(const DashboardRefreshed()));
  setUp(() {
    bloc = MockDashboardBloc();
    profileBloc = MockProfileBloc();
    when(() => profileBloc.state).thenReturn(const ProfileState());
  });

  DashboardState ready({List<SpendingEntity>? withSpendings}) => DashboardState(
    status: DashboardStatus.ready,
    user: const UserEntity(id: 'u-1', firstName: 'Ayesha'),
    incomes: [
      IncomeEntity(
        id: 'i-1',
        type: IncomeType.salary,
        amount: 10000,
        date: DateTime(2026, 3, 1),
      ),
    ],
    spendings: withSpendings ?? spendings,
  );

  Future<void> pump(WidgetTester tester, Widget child) {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    return tester.pumpApp(
      child,
      blocs: [
        BlocProvider<DashboardBloc>.value(value: bloc),
        BlocProvider<ProfileBloc>.value(value: profileBloc),
      ],
    );
  }

  testWidgets('Home lists the 4 most recent spendings with formatted '
      'amounts and relative times', (tester) async {
    when(() => bloc.state).thenReturn(ready());
    await pump(tester, HomeScreen(clock: () => now));

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('home-spending-s-4')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Recent spendings'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-spending-s-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-spending-s-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-spending-s-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-spending-s-5')), findsNothing);
    expect(find.text('-250'), findsOneWidget);
    expect(find.text('-4,000'), findsOneWidget);
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('Food, 5m ago'), findsOneWidget);
    expect(find.text('Transportation, Yesterday'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('home-spending-s-1'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('home-spending-s-2'))).dy,
      ),
    );
  });

  testWidgets('Home shows an empty state when there are no spendings', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(ready(withSpendings: const []));
    await pump(tester, HomeScreen(clock: () => now));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('home-spendings-empty')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('No spendings yet'), findsOneWidget);
  });

  testWidgets('"See all" on Recent spendings switches to Transactions with '
      'Spendings selected', (tester) async {
    when(() => bloc.state).thenReturn(ready());
    final controller = CupertinoTabController();
    addTearDown(controller.dispose);
    await pump(tester, BottomNavBar(controller: controller));

    final seeAll = find.byKey(const ValueKey('home-spendings-see-all'));
    await tester.scrollUntilVisible(
      seeAll,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(seeAll);
    await tester.pumpAndSettle();

    expect(controller.index, AppTab.transactions.index);
    expect(find.byType(MainTransactionsScreen), findsOneWidget);
    // The tab uses the real clock, so check the segment, not the cards.
    String header() =>
        tester
            .widget<Text>(find.byKey(const ValueKey('transactions-count')))
            .data!;
    expect(header(), contains('spendings'));

    // Tapping this month's income brings the Income segment back.
    controller.index = AppTab.home.index;
    await tester.pumpAndSettle();
    final income = find.byKey(const ValueKey('home-month-income'));
    await tester.scrollUntilVisible(
      income,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(income);
    await tester.pumpAndSettle();
    expect(controller.index, AppTab.transactions.index);
    expect(header(), contains('incomes'));
  });
}
