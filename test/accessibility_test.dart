import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/toast.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/reset_password_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_up_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/verify_reset_code_screen.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_contributions_use_case.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/cubit/contributions_cubit.dart';
import 'package:wisefox/features/dashboard/presentation/screens/saving_detail_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/bottom_nav_bar.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/contribution_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_form_sheet.dart';
import 'package:wisefox/features/onboarding/data/onboarding_store.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/change_password_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/settings_screen.dart';

import 'helpers/pump_app.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState>
    implements AuthBloc {}

class _MockSessionBloc extends MockBloc<SessionEvent, SessionState>
    implements SessionBloc {}

class _MockDashboardBloc extends MockBloc<DashboardEvent, DashboardState>
    implements DashboardBloc {}

class _MockProfileBloc extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

class _MockFetchContributions extends Mock
    implements FetchContributionsUseCase {}

/// Walks every main screen and form sheet and checks Flutter's
/// accessibility guidelines: tap targets of at least 44x44 (iOS), a label on
/// everything tappable, and WCAG AA text contrast.
///
/// Tap targets follow Apple's 44 pt (`kMinInteractiveDimensionCupertino`),
/// the size the plan asks for in this Cupertino-first app. Android's 48 dp
/// guideline is not asserted: Cupertino list tiles, the back chevron and
/// the "See all" links are 44 px by design.
///
/// Contrast is checked on the screens with solid backgrounds (onboarding is
/// plain white). The gradient screens (splash, auth, profile) use the
/// white-on-gradient brand look, which the pixel sampler can't judge fairly
/// (a text box spans several gradient stops), so they only get the
/// tap-target checks. Two intended exceptions are also left out on the
/// checked screens:
/// - Home's balance card and the Savings header are the same gradient look
///   ("This month", Income, Spendings and their amounts over a translucent
///   pill; the "Savings" title).
/// - The primary buttons are white bold text on the solid brand purple
///   (3.1:1) or green (3.3:1) fill: "Save", "Add money" and "Withdraw".
///   They meet the 3:1 large-text level, not 4.5:1, and keep the brand look.
void main() {
  // The design size, and a small phone (720x1280 at 320 dpi), where the
  // ScreenUtil-scaled sizes shrink by a quarter.
  final screenSizes = ValueVariant<Size>({
    const Size(393, 873),
    const Size(360, 640),
  });
  final now = DateTime.now();
  final goal = SavingEntity(
    id: 'g-1',
    category: SavingsCategory.electronicGadget,
    description: 'New laptop',
    totalAmount: 250000,
    savedAmount: 60000,
    deadline: DateTime(now.year + 1, now.month, 1),
  );
  final dashboardReady = DashboardState(
    status: DashboardStatus.ready,
    user: const UserEntity(id: 'u1', firstName: 'Demo', lastName: 'Fox'),
    incomes: [
      for (final (i, type) in IncomeType.values.indexed)
        IncomeEntity(
          id: 'i-$i',
          type: type,
          amount: 1500.0 * (i + 1),
          date: now.subtract(Duration(hours: i + 1)),
        ),
    ],
    spendings: [
      for (final (i, category) in SpendingCategory.values.indexed)
        SpendingEntity(
          id: 's-$i',
          category: category,
          description: 'Spending $i',
          amount: 250.0 * (i + 1),
          date: now.subtract(Duration(hours: i + 1)),
        ),
    ],
    savings: [goal],
  );
  const profile = ProfileEntity(
    id: 'u1',
    email: 'demo@wisefox.test',
    firstName: 'Demo',
    lastName: 'Fox',
  );

  late _MockAuthBloc auth;
  late _MockSessionBloc session;
  late _MockDashboardBloc dashboard;
  late _MockProfileBloc profileBloc;
  late _MockFetchContributions fetch;

  setUpAll(() {
    registerFallbackValue(const DashboardRefreshed());
    registerFallbackValue(const ProfileRefreshed());
    registerFallbackValue('');
  });

  setUp(() {
    auth = _MockAuthBloc();
    session = _MockSessionBloc();
    dashboard = _MockDashboardBloc();
    profileBloc = _MockProfileBloc();
    fetch = _MockFetchContributions();
    whenListen(
      auth,
      const Stream<AuthState>.empty(),
      initialState: const AuthState(),
    );
    whenListen(
      session,
      const Stream<SessionState>.empty(),
      initialState: const SessionState(status: SessionStatus.unauthenticated),
    );
    whenListen(
      dashboard,
      const Stream<DashboardState>.empty(),
      initialState: dashboardReady,
    );
    whenListen(
      profileBloc,
      const Stream<ProfileState>.empty(),
      initialState: const ProfileState(
        status: ProfileStatus.ready,
        profile: profile,
      ),
    );
    when(() => fetch(any())).thenAnswer(
      (_) async => Right([
        SavingContributionEntity(
          id: 'c-1',
          savingId: 'g-1',
          amount: 60000,
          date: now.subtract(const Duration(days: 3)),
          note: 'Bonus',
        ),
      ]),
    );
    PackageInfo.setMockInitialValues(
      appName: 'WiseFox',
      packageName: 'com.zephyro.wisefox',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  tearDown(Toast.dismiss);

  Future<void> pump(WidgetTester tester, Widget screen) async {
    final size = screenSizes.currentValue!;
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpApp(
      screen,
      blocs: [
        BlocProvider<AuthBloc>.value(value: auth),
        BlocProvider<SessionBloc>.value(value: session),
        BlocProvider<DashboardBloc>.value(value: dashboard),
        BlocProvider<ProfileBloc>.value(value: profileBloc),
      ],
    );
    await tester.pumpAndSettle();
  }

  /// Labels of the primary buttons, see the exceptions above.
  const primaryButtons = {'Save', 'Add money', 'Withdraw'};

  /// Checks the tap-target and label guidelines, and text contrast when
  /// [contrast] is set, ignoring contrast failures of nodes labelled with
  /// one of [contrastExceptions].
  Future<void> expectGuidelines(
    WidgetTester tester, {
    bool contrast = true,
    Set<String> contrastExceptions = const {},
  }) async {
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    if (!contrast) return;
    final result = await textContrastGuideline.evaluate(tester);
    if (result.passed) return;
    // The reason lists one "SemanticsNode#..." entry per failing node.
    final failures =
        result.reason!
            .split(RegExp(r'(?=SemanticsNode#)'))
            .where((entry) => entry.startsWith('SemanticsNode#'))
            .where((entry) {
              final label = RegExp(r'label: "([^"]*)"').firstMatch(entry);
              return !contrastExceptions.contains(label?.group(1));
            })
            .toList();
    if (failures.isNotEmpty) fail(failures.join());
  }

  /// Pumps [screen] and checks it; [contrast] as in [expectGuidelines].
  void screenTest(String name, Widget screen, {bool contrast = true}) {
    testWidgets('$name meets the accessibility guidelines', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, screen);
      await expectGuidelines(tester, contrast: contrast);
      semantics.dispose();
    }, variant: screenSizes);
  }

  group('signed out', () {
    screenTest(
      'Onboarding',
      OnboardingScreens(store: InMemoryOnboardingStore()),
    );
    screenTest('Sign in', const SignInScreen(), contrast: false);
    screenTest('Sign up', const SignUpScreen(), contrast: false);
    screenTest('Reset password', const ResetPasswordScreen(), contrast: false);
    screenTest(
      'Verify reset code',
      const VerifyResetCodeScreen(email: 'demo@wisefox.test'),
      contrast: false,
    );
  });

  group('tabs', () {
    for (final tab in AppTab.values) {
      testWidgets('the ${tab.name} tab meets the accessibility guidelines', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final controller = CupertinoTabController(initialIndex: tab.index);
        addTearDown(controller.dispose);
        await pump(tester, BottomNavBar(controller: controller));
        await expectGuidelines(
          tester,
          contrastExceptions: {
            // Home's balance card, see the exceptions above.
            'This month',
            'Income',
            'Spendings',
            formatMoney(dashboardReady.monthIncome, signed: true),
            formatMoney(-dashboardReady.monthSpending),
            // The Savings header is the same gradient card.
            'Savings',
          },
        );
        semantics.dispose();
      }, variant: screenSizes);
    }

    for (final tab in AppTab.values) {
      testWidgets('the ${tab.name} tab with a failed first load meets the '
          'accessibility guidelines', (tester) async {
        whenListen(
          dashboard,
          const Stream<DashboardState>.empty(),
          initialState: const DashboardState(
            status: DashboardStatus.failure,
            loadError: "Can't reach the server",
          ),
        );
        final semantics = tester.ensureSemantics();
        final controller = CupertinoTabController(initialIndex: tab.index);
        addTearDown(controller.dispose);
        await pump(tester, BottomNavBar(controller: controller));
        expect(find.byType(ErrorRetry), findsOneWidget);
        await expectGuidelines(tester, contrast: false);
        semantics.dispose();
      }, variant: screenSizes);
    }

    testWidgets('the tab bar items are labelled', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, const BottomNavBar());
      for (final label in ['Home', 'Transactions', 'Statistics', 'Savings']) {
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }
      semantics.dispose();
    }, variant: screenSizes);

    testWidgets('the goal detail screen meets the accessibility guidelines', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        BlocProvider<ContributionsCubit>(
          create:
              (_) =>
                  ContributionsCubit(fetchContributionsUseCase: fetch)
                    ..load('g-1'),
          child: const SavingDetailScreen(savingId: 'g-1'),
        ),
      );
      await expectGuidelines(tester, contrastExceptions: primaryButtons);
      semantics.dispose();
    }, variant: screenSizes);
  });

  group('profile', () {
    screenTest('Profile', const ProfileScreen(), contrast: false);
    screenTest('Edit profile', const EditProfileScreen(), contrast: false);
    screenTest('Settings', const SettingsScreen(), contrast: false);
    screenTest(
      'Change password',
      const ChangePasswordScreen(),
      contrast: false,
    );
    screenTest('Delete account', const DeleteAccountScreen(), contrast: false);
  });

  group('form sheets', () {
    void sheetTest(String name, Widget sheet) {
      testWidgets('the $name sheet meets the accessibility guidelines', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await pump(
          tester,
          CupertinoPageScaffold(
            child: CupertinoPopupSurface(isSurfacePainted: true, child: sheet),
          ),
        );
        await expectGuidelines(tester, contrastExceptions: primaryButtons);
        semantics.dispose();
      }, variant: screenSizes);
    }

    sheetTest('income', const TransactionFormSheet.income());
    sheetTest('spending', const TransactionFormSheet.spending());
    sheetTest('savings goal', const SavingsBottomSheet());
    sheetTest(
      'contribution',
      const ContributionSheet(isWithdrawal: false, maxAmount: 1000),
    );
  });
}
