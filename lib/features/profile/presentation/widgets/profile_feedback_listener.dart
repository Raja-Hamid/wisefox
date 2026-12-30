import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';

/// The single place that turns [ProfileAction]s into dialogs. Mounted once
/// by the authenticated shell, above every tab.
///
/// - pending: a loading dialog, except for photo changes, where Edit Profile
///   shows a spinner over the avatar.
/// - success: a success dialog, except for sign-out and account deletion,
///   where the loading dialog is closed (the session gate navigates; a
///   deletion also shows a toast on the root overlay, which outlives the
///   shell), and photo and currency changes, which show a toast (the
///   avatar and the checkmark already show the result).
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
        if (ProfileState.isAvatarOperation(action.operation)) return;
        DialogHelpers.showLoading(context, loadingTitle(action.operation));
      case ProfileActionKind.failure:
        DialogHelpers.showError(context, action.message);
      case ProfileActionKind.success:
        if (endsSession(action.operation)) {
          DialogHelpers.closeDialog(context);
          if (action.operation == ProfileOperation.deleteAccount) {
            DialogHelpers.showToast(context, action.message);
          }
        } else if (showsToast(action.operation)) {
          // Photo changes showed no loading dialog, so they leave alone any
          // other one (another tab's change may have opened it).
          if (!ProfileState.isAvatarOperation(action.operation)) {
            DialogHelpers.closeDialog(context);
          }
          DialogHelpers.showToast(context, action.message);
        } else {
          DialogHelpers.showSuccess(context, action.message);
        }
    }
  }

  /// Changes whose success is a toast rather than a dialog.
  static bool showsToast(ProfileOperation operation) =>
      ProfileState.isAvatarOperation(operation) ||
      operation == ProfileOperation.changeCurrency;

  static bool endsSession(ProfileOperation operation) =>
      operation == ProfileOperation.signOut ||
      operation == ProfileOperation.deleteAccount;

  static String loadingTitle(ProfileOperation operation) {
    switch (operation) {
      case ProfileOperation.updateProfile:
        return 'Updating profile';
      case ProfileOperation.changePassword:
        return 'Updating password';
      case ProfileOperation.changeAvatar:
        return 'Uploading photo';
      case ProfileOperation.removeAvatar:
        return 'Removing photo';
      case ProfileOperation.changeCurrency:
        return 'Updating currency';
      case ProfileOperation.deleteAccount:
        return 'Deleting account';
      case ProfileOperation.signOut:
        return 'Signing out';
    }
  }
}
