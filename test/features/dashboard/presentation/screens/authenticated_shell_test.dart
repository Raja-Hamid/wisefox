import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/widgets/glass_tab_bar.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/toast.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/screens/authenticated_shell.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/statistics_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/bottom_nav_bar.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';

import '../../../../helpers/pump_app.dart';

class _MockDashboardBloc extends MockBloc<DashboardEvent, DashboardState>
    implements DashboardBloc {}

class _MockProfileBloc extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

class _MockSessionBloc extends MockBloc<SessionEvent, SessionState>
    implements SessionBloc {}

/// The shell's tests. Every tab lays out at the test font's width, so any
/// RenderFlex overflow fails the test.
void shellTest(String description, Future<void> Function(WidgetTester) body) =>
    testWidgets(description, body);

void main() {
  late _MockDashboardBloc dashboard;
  late _MockProfileBloc profile;
  late _MockSessionBloc session;
  late StreamController<ProfileState> profileStates;
  late StreamController<SessionState> sessionStates;

  const profileEntity = ProfileEntity(
    id: 'u1',
    email: 'demo@wisefox.test',
    firstName: 'Demo',
    lastName: 'Fox',
  );
  const dashboardReady = DashboardState(
    status: DashboardStatus.ready,
    user: UserEntity(id: 'u1', firstName: 'Demo', lastName: 'Fox'),
  );

  setUpAll(() {
    registerFallbackValue(const DashboardRefreshed());
    registerFallbackValue(const ProfileRefreshed());
    registerFallbackValue(const WelcomeShown());
  });

  setUp(() {
    dashboard = _MockDashboardBloc();
    profile = _MockProfileBloc();
    session = _MockSessionBloc();
    profileStates = StreamController<ProfileState>.broadcast();
    sessionStates = StreamController<SessionState>.broadcast();
    whenListen(
      dashboard,
      const Stream<DashboardState>.empty(),
      initialState: dashboardReady,
    );
    whenListen(
      profile,
      profileStates.stream,
      initialState: const ProfileState(),
    );
  });

  tearDown(() async {
    Toast.dismiss();
    await profileStates.close();
    await sessionStates.close();
  });

  Future<void> pumpShell(
    WidgetTester tester, {
    Widget child = const SizedBox.shrink(),
    SessionState session0 = const SessionState(
      status: SessionStatus.authenticated,
    ),
  }) async {
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    whenListen(session, sessionStates.stream, initialState: session0);
    await tester.pumpApp(
      AuthenticatedShellView(child: child),
      blocs: [
        BlocProvider<SessionBloc>.value(value: session),
        BlocProvider<DashboardBloc>.value(value: dashboard),
        BlocProvider<ProfileBloc>.value(value: profile),
      ],
    );
    await tester.pump();
  }

  shellTest('a new profile is forwarded to the dashboard as UserUpdated', (
    tester,
  ) async {
    await pumpShell(tester);
    profileStates.add(
      const ProfileState(status: ProfileStatus.ready, profile: profileEntity),
    );
    await tester.pump();
    verify(() => dashboard.add(const UserUpdated(profileEntity))).called(1);

    // The same profile again (e.g. a pending action) is not forwarded.
    profileStates.add(
      const ProfileState(status: ProfileStatus.ready, profile: profileEntity),
    );
    await tester.pump();
    verifyNever(() => dashboard.add(any(that: isA<UserUpdated>())));
  });

  shellTest('a sign-up flagged before the shell appeared shows the welcome '
      'toast once', (tester) async {
    await pumpShell(
      tester,
      session0: const SessionState(
        status: SessionStatus.authenticated,
        justSignedUp: true,
      ),
    );
    await tester.pump();
    expect(find.text(AuthenticatedShellView.welcomeMessage), findsOneWidget);
    verify(() => session.add(const WelcomeShown())).called(1);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(AuthenticatedShellView.welcomeMessage), findsNothing);
  });

  shellTest('a sign-up flagged after the shell appeared shows the toast', (
    tester,
  ) async {
    await pumpShell(tester);
    expect(find.text(AuthenticatedShellView.welcomeMessage), findsNothing);
    sessionStates.add(
      const SessionState(
        status: SessionStatus.authenticated,
        justSignedUp: true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(AuthenticatedShellView.welcomeMessage), findsOneWidget);
    verify(() => session.add(const WelcomeShown())).called(1);
    await tester.pump(const Duration(seconds: 3));
  });

  group('tabs', () {
    shellTest('"See all" switches tabs instead of pushing a copy', (
      tester,
    ) async {
      final controller = CupertinoTabController();
      addTearDown(controller.dispose);
      await pumpShell(tester, child: BottomNavBar(controller: controller));
      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('home-spendings-see-all')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.index, AppTab.transactions.index);
      // Exactly one MainTransactions screen: the tab's own.
      expect(
        find.byType(MainTransactionsScreen, skipOffstage: false),
        findsOneWidget,
      );
    });

    shellTest("Home's chart See all opens Statistics on this week, and every "
        'section lays out without overflow', (tester) async {
      // Entries dated now, so this week, month and year all have data and
      // Statistics draws every chart, the donut and the rate cards.
      final now = DateTime.now();
      whenListen(
        dashboard,
        const Stream<DashboardState>.empty(),
        initialState: DashboardState(
          status: DashboardStatus.ready,
          user: dashboardReady.user,
          incomes: [
            for (final (i, type) in IncomeType.values.indexed)
              IncomeEntity(
                id: 'i-$i',
                type: type,
                amount: 98765.43 - i * 1000,
                date: now,
              ),
          ],
          spendings: [
            for (final (i, category) in SpendingCategory.values.indexed)
              SpendingEntity(
                id: 's-$i',
                category: category,
                description: 'Something with a long description $i',
                amount: 12345.67 + i * 1000,
                date: now,
              ),
          ],
        ),
      );
      final controller = CupertinoTabController();
      addTearDown(controller.dispose);
      await pumpShell(tester, child: BottomNavBar(controller: controller));
      final seeAll = find.byKey(const ValueKey('home-chart-see-all'));
      await tester.ensureVisible(seeAll);
      await tester.pumpAndSettle();
      await tester.tap(seeAll);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.index, AppTab.statistics.index);
      final stats = find.byType(StatisticsScreen);
      expect(stats, findsOneWidget);
      Finder inStats(String key) =>
          find.descendant(of: stats, matching: find.byKey(ValueKey(key)));
      expect(
        tester.widget<Text>(inStats('stats-period-label')).data,
        StatsPeriod.containing(StatsPeriodKind.week, now).label,
      );
      // Home's chart and the Week view show the same total.
      expect(
        tester.widget<Text>(inStats('expense-chart-total')).data,
        'Rs. 71,728.35',
      );
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(
                  const ValueKey('home-expense-chart'),
                  skipOffstage: false,
                ),
                matching: find.byKey(
                  const ValueKey('expense-chart-total'),
                  skipOffstage: false,
                ),
              ),
            )
            .data,
        'Rs. 71,728.35',
      );
      for (final key in [
        'spending-donut',
        'income-source-salary',
        'incomes-more',
        'stats-rate-largest',
        'stats-rate-smallest',
        'stats-rate-savings',
      ]) {
        await tester.scrollUntilVisible(
          inStats(key),
          200,
          scrollable:
              find
                  .descendant(of: stats, matching: find.byType(Scrollable))
                  .first,
        );
        await tester.pump();
        expect(inStats(key), findsOneWidget, reason: key);
      }
      expect(tester.takeException(), isNull);
    });

    shellTest('Profile opens inside the Home tab, keeps the tab bar and '
        'reads the shell ProfileBloc', (tester) async {
      when(() => profile.state).thenReturn(
        const ProfileState(status: ProfileStatus.ready, profile: profileEntity),
      );
      await pumpShell(tester, child: const BottomNavBar());
      await tester.tap(find.byType(UserAvatar));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ProfileScreen),
          matching: find.text('Demo Fox'),
        ),
        findsOneWidget,
      );
      expect(find.byType(GlassTabBar), findsOneWidget);
    });
  });
}
