import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/bottom_nav_bar.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/dashboard_feedback_listener.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/widgets/profile_feedback_listener.dart';

/// Everything a signed-in user sees. The session gate pushes it on
/// `authenticated` and removes it on sign-out.
///
/// It creates fresh [DashboardBloc] and [ProfileBloc] instances and starts
/// their first fetch, so they are disposed with the shell and the next user
/// never sees the previous user's data.
class AuthenticatedShell extends StatelessWidget {
  const AuthenticatedShell({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<DashboardBloc>(
          create: (_) => di<DashboardBloc>()..add(const DashboardStarted()),
        ),
        BlocProvider<ProfileBloc>(
          create: (_) => di<ProfileBloc>()..add(const ProfileStarted()),
        ),
      ],
      child: const AuthenticatedShellView(child: BottomNavBar()),
    );
  }
}

/// The shell's listeners, separate from the providers so tests can supply
/// their own blocs.
///
/// - The single feedback listener per bloc (screens add no dialog
///   listeners of their own).
/// - Profile changes are forwarded to the dashboard as [UserUpdated], so the
///   name on Home never goes stale.
/// - After a sign-up, a one-time welcome toast.
class AuthenticatedShellView extends StatefulWidget {
  final Widget child;

  const AuthenticatedShellView({super.key, required this.child});

  static const String welcomeMessage = 'Account created. Welcome to WiseFox!';

  @override
  State<AuthenticatedShellView> createState() => _AuthenticatedShellViewState();
}

class _AuthenticatedShellViewState extends State<AuthenticatedShellView> {
  @override
  void initState() {
    super.initState();
    // The sign-up may have been flagged before this shell was pushed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<SessionBloc>().state.justSignedUp) _welcome();
    });
  }

  void _welcome() {
    DialogHelpers.showToast(context, AuthenticatedShellView.welcomeMessage);
    context.read<SessionBloc>().add(const WelcomeShown());
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<SessionBloc, SessionState>(
          listenWhen: (p, c) => !p.justSignedUp && c.justSignedUp,
          listener: (_, _) => _welcome(),
        ),
        BlocListener<ProfileBloc, ProfileState>(
          listenWhen: ProfileState.profileChanged,
          listener:
              (context, state) => context.read<DashboardBloc>().add(
                UserUpdated(state.profile!),
              ),
        ),
      ],
      child: DashboardFeedbackListener(
        child: ProfileFeedbackListener(child: widget.child),
      ),
    );
  }
}
