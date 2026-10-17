import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';

/// The single place that turns dashboard changes into dialogs. Mount it once,
/// above every tab (the authenticated shell does this); screens must not add
/// their own dialog listeners.
///
/// It fires once per [DashboardAction] (by `id`): `pending` shows the loading
/// dialog, `failed` replaces it with an error, anything else with a success
/// message. Fetches never reach it; screens show those inline.
class DashboardFeedbackListener extends StatelessWidget {
  final Widget child;

  const DashboardFeedbackListener({super.key, required this.child});

  /// The `listenWhen` used by this listener; exposed for a shell that wants to
  /// combine listeners.
  static bool shouldListen(DashboardState previous, DashboardState current) =>
      current.action != null && previous.action?.id != current.action?.id;

  /// Shows the dialog for [action].
  static void handle(BuildContext context, DashboardAction action) {
    if (action.isPending) {
      DialogHelpers.showLoading(context, action.message);
    } else if (action.isFailure) {
      DialogHelpers.showError(context, action.message);
    } else {
      DialogHelpers.showSuccess(context, action.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<DashboardBloc, DashboardState>(
      listenWhen: shouldListen,
      listener: (context, state) => handle(context, state.action!),
      child: child,
    );
  }
}
