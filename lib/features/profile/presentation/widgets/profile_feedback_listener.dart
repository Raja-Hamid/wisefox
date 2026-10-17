import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';

/// The single place that turns [ProfileAction]s into dialogs. Mounted once
/// by the authenticated shell, above every tab.
///
/// - pending: a loading dialog.
/// - success: a success dialog, except for sign-out and account deletion,
///   where only the loading dialog is closed (the session gate navigates).
/// - failure: an error dialog with the message.
///
/// Fetch errors are not shown here; screens show them inline.
class ProfileFeedbackListener extends StatelessWidget {
  final Widget child;

  const ProfileFeedbackListener({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileBloc, ProfileState>(
      listenWhen: ProfileState.actionChanged,
      listener: (context, state) => _show(context, state.action!),
      child: child,
    );
  }

  static void _show(BuildContext context, ProfileAction action) {
    switch (action.kind) {
      case ProfileActionKind.pending:
        DialogHelpers.showLoading(context, loadingTitle(action.operation));
      case ProfileActionKind.failure:
        DialogHelpers.showError(context, action.message);
      case ProfileActionKind.success:
        if (endsSession(action.operation)) {
          DialogHelpers.closeDialog(context);
        } else {
          DialogHelpers.showSuccess(context, action.message);
        }
    }
  }

  static bool endsSession(ProfileOperation operation) =>
      operation == ProfileOperation.signOut ||
      operation == ProfileOperation.deleteAccount;

  static String loadingTitle(ProfileOperation operation) {
    switch (operation) {
      case ProfileOperation.updateProfile:
        return 'Updating Profile';
      case ProfileOperation.changePassword:
        return 'Updating Password';
      case ProfileOperation.changeAvatar:
        return 'Uploading Photo';
      case ProfileOperation.removeAvatar:
        return 'Removing Photo';
      case ProfileOperation.changeCurrency:
        return 'Updating Currency';
      case ProfileOperation.deleteAccount:
        return 'Deleting Account';
      case ProfileOperation.signOut:
        return 'Signing Out';
    }
  }
}
