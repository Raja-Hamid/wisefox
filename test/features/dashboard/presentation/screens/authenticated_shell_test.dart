import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/toast.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/screens/authenticated_shell.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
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

/// Ignores RenderFlex overflow reports (wider test font, fixed-size cards;
/// their layout is Phase 3 work).
void shellTest(String description, Future<void> Function(WidgetTester) body) {
  testWidgets(description, (tester) async {
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      original?.call(details);
    };
    try {
      await body(tester);
    } finally {
      FlutterError.onError = original;
    }
  });
}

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

      await tester.tap(find.text('See all').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.index, AppTab.transactions.index);
      // Exactly one MainTransactions screen: the tab's own.
      expect(
        find.byType(MainTransactionsScreen, skipOffstage: false),
        findsOneWidget,
      );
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
      expect(find.byType(CupertinoTabBar), findsOneWidget);
    });
  });
}
