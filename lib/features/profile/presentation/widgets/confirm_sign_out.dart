import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';

/// Asks before signing out, then sends [SignOutRequested]. Used by Profile
/// and Settings; the session gate handles navigation after.
Future<void> confirmSignOut(BuildContext context) async {
  final bloc = context.read<ProfileBloc>();
  if (bloc.state.isBusy) return;
  final confirmed = await DialogHelpers.showConfirm(
    context,
    title: 'Sign out',
    message: 'Are you sure you want to sign out?',
    confirmLabel: 'Sign out',
    destructive: true,
  );
  // The screen (and the shell's bloc) may be gone if the session ended
  // while the dialog was open.
  if (!confirmed || !context.mounted) return;
  context.read<ProfileBloc>().add(const SignOutRequested());
}
