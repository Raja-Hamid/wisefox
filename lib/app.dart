import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/authenticated_shell.dart';
import 'package:wisefox/features/onboarding/data/onboarding_store.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/features/onboarding/presentation/screens/splash_screen.dart';

/// The app with its session gate. Expects [SessionBloc] (already started)
/// and [AuthBloc] above it.
///
/// Only the gate navigates between the signed-out and signed-in worlds, and
/// only when [SessionState.status] changes, so token refreshes and
/// `userUpdated` events never rebuild the shell:
/// - `unknown`: the splash stays up.
/// - `authenticated`: the shell replaces everything.
/// - `unauthenticated`: Onboarding on the very first launch, Sign In
///   otherwise (always Sign In after a sign-out). The stack is replaced, so
///   there is nothing to swipe back to.
/// - `recovering`: nothing; the user stays on the reset screen. Going from
///   `recovering` to `unauthenticated` (reset abandoned) also stays put.
class WiseFoxApp extends StatefulWidget {
  static const _fontFamily = 'Plus Jakarta Sans';

  /// The brand colour (instead of system blue) and the font. The body text style has no
  /// colour, so widgets that style text from the theme (such as
  /// CupertinoListSection headers) need an explicit one.
  ///
  /// Buttons, tab labels and navigation bar titles don't inherit the body text
  /// style, so they need the font set as well. Their styles keep
  /// Cupertino's sizes and weights; a button supplies its own colour.
  static const theme = CupertinoThemeData(
    primaryColor: AppColors.indigo,
    textTheme: CupertinoTextThemeData(
      textStyle: TextStyle(fontFamily: _fontFamily),
      actionTextStyle: TextStyle(
        inherit: false,
        fontFamily: _fontFamily,
        fontSize: 17,
        textBaseline: TextBaseline.alphabetic,
        decoration: TextDecoration.none,
      ),
      actionSmallTextStyle: TextStyle(
        inherit: false,
        fontFamily: _fontFamily,
        fontSize: 15,
        textBaseline: TextBaseline.alphabetic,
        decoration: TextDecoration.none,
      ),
      tabLabelTextStyle: TextStyle(
        inherit: false,
        fontFamily: _fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: CupertinoColors.inactiveGray,
        textBaseline: TextBaseline.alphabetic,
        decoration: TextDecoration.none,
      ),
      dateTimePickerTextStyle: TextStyle(
        inherit: false,
        fontFamily: _fontFamily,
        fontSize: 20,
        color: AppColors.ink,
        textBaseline: TextBaseline.alphabetic,
        decoration: TextDecoration.none,
      ),
      navTitleTextStyle: TextStyle(
        inherit: false,
        fontFamily: _fontFamily,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: CupertinoColors.label,
        textBaseline: TextBaseline.alphabetic,
        decoration: TextDecoration.none,
      ),
    ),
  );

  final OnboardingStore onboardingStore;

  /// The signed-in root. Tests replace it.
  final WidgetBuilder shellBuilder;

  /// Extra root-navigator observers (tests).
  final List<NavigatorObserver> navigatorObservers;

  const WiseFoxApp({
    super.key,
    required this.onboardingStore,
    this.shellBuilder = _defaultShell,
    this.navigatorObservers = const [],
  });

  static Widget _defaultShell(BuildContext context) =>
      const AuthenticatedShell();

  @override
  State<WiseFoxApp> createState() => _WiseFoxAppState();
}

class _WiseFoxAppState extends State<WiseFoxApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  /// Bumped on every routing decision, so a slow onboarding-flag read can't
  /// override a newer status.
  int _routeToken = 0;

  @override
  void initState() {
    super.initState();
    // The session may have resolved before the first frame; a BlocListener
    // only sees later changes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _onStatus(context.read<SessionBloc>().state.status);
    });
  }

  /// The status the gate last routed for.
  SessionStatus _status = SessionStatus.unknown;

  void _onStatus(SessionStatus status) {
    final previous = _status;
    if (previous == status) return;
    _status = status;
    _route(previous, status);
  }

  Future<void> _route(SessionStatus previous, SessionStatus status) async {
    final token = ++_routeToken;
    switch (status) {
      case SessionStatus.unknown:
      case SessionStatus.recovering:
        return;
      case SessionStatus.authenticated:
        _replaceAll(widget.shellBuilder);
      case SessionStatus.unauthenticated:
        // Abandoning a reset: the reset screen sits on the signed-out
        // stack (above Sign In), so the user is already where they belong.
        if (previous == SessionStatus.recovering) return;
        // Leaving a session (sign-out, account deletion, an expired
        // session) always lands on Sign In.
        var showOnboarding = false;
        if (previous == SessionStatus.unknown) {
          showOnboarding = !await widget.onboardingStore.isSeen();
          if (!mounted || token != _routeToken) return;
        }
        _replaceAll(
          showOnboarding
              ? (_) => OnboardingScreens(store: widget.onboardingStore)
              : (_) => const SignInScreen(),
        );
    }
  }

  void _replaceAll(WidgetBuilder builder) {
    _navigatorKey.currentState?.pushAndRemoveUntil(
      CupertinoPageRoute<void>(builder: builder),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      navigatorKey: _navigatorKey,
      navigatorObservers: widget.navigatorObservers,
      debugShowCheckedModeBanner: false,
      theme: WiseFoxApp.theme,
      builder:
          (context, child) => MultiBlocListener(
            listeners: [
              BlocListener<SessionBloc, SessionState>(
                listenWhen: SessionState.statusChanged,
                listener: (context, state) => _onStatus(state.status),
              ),
              // The Sign Up screen may already be gone when its result
              // arrives (the session opens first), so the welcome is
              // flagged here.
              BlocListener<AuthBloc, AuthState>(
                listenWhen: AuthState.actionChanged,
                listener: (context, state) {
                  final action = state.action!;
                  if (action.operation == AuthOperation.signUp &&
                      !action.isFailure &&
                      !(state.signUpResult?.needsEmailConfirmation ?? true)) {
                    context.read<SessionBloc>().add(const SignUpCompleted());
                  }
                },
              ),
            ],
            child: child ?? const SizedBox.shrink(),
          ),
      home: const SplashScreen(),
    );
  }
}
