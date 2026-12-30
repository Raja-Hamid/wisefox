import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:wisefox/core/common/widgets/toast.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// One choice in [DialogHelpers.showActionSheet]: its label, whether it is
/// destructive (shown in red), and the value returned when it is tapped.
typedef SheetAction<T> = (String label, bool isDestructive, T value);

/// Modal feedback for changes (saves, deletes, sign-out). Fetches should show
/// inline spinners instead; modal dialogs are for changes only.
///
/// Every dialog goes on the root navigator. The loading dialog's route is
/// remembered, and only that route is ever removed, so closing feedback can
/// never pop a real page.
class DialogHelpers {
  DialogHelpers._();

  // Cupertino's dialogs and action sheets don't use the app's font, so their
  // texts set it themselves.
  static TextStyle _style(BuildContext context) =>
      CupertinoTheme.of(context).textTheme.textStyle;

  static TextStyle titleStyle(BuildContext context) => _style(
    context,
  ).copyWith(color: AppColors.ink, fontSize: 17, fontWeight: FontWeight.w700);

  static TextStyle messageStyle(BuildContext context) =>
      _style(context).copyWith(color: AppColors.muted, fontSize: 14);

  static TextStyle actionStyle(
    BuildContext context, {
    bool bold = false,
    bool destructive = false,
  }) => _style(context).copyWith(
    color: destructive ? AppColors.danger : AppColors.indigo,
    fontSize: 17,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
  );

  static Route<void>? _loadingRoute;

  /// Whether the tracked loading dialog is still on a navigator.
  static bool get isLoadingShown => _loadingRoute?.isActive ?? false;

  static NavigatorState? _rootNavigator(BuildContext context) {
    if (context.mounted) {
      final navigator = Navigator.maybeOf(context, rootNavigator: true);
      if (navigator != null && navigator.mounted) return navigator;
    }
    // Fall back to the navigator the loading dialog lives on, so a listener
    // whose screen was just replaced can still show feedback.
    final fallback = _loadingRoute?.navigator;
    return (fallback != null && fallback.mounted) ? fallback : null;
  }

  /// Shows a non-dismissible loading dialog. Any loading dialog already shown
  /// is replaced, so there is never more than one.
  static void showLoading(BuildContext context, String title) {
    final navigator = _rootNavigator(context);
    if (navigator == null) return;
    closeDialog(context);

    final route = CupertinoDialogRoute<void>(
      context: navigator.context,
      barrierDismissible: false,
      builder:
          (context) => PopScope(
            canPop: false,
            child: CupertinoAlertDialog(
              title: Text(title, style: titleStyle(context)),
              content: const Padding(
                padding: EdgeInsets.only(top: 12),
                child: CupertinoActivityIndicator(),
              ),
            ),
          ),
    );
    _loadingRoute = route;
    navigator.push(route).whenComplete(() {
      if (identical(_loadingRoute, route)) _loadingRoute = null;
    });
  }

  /// Removes the tracked loading dialog. Does nothing if none is shown; it
  /// never pops any other route.
  static void closeDialog(BuildContext context) {
    final route = _loadingRoute;
    _loadingRoute = null;
    if (route == null || !route.isActive) return;
    route.navigator?.removeRoute(route);
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    void Function()? onPressed,
  }) {
    _showMessage(context, 'Success', message, onPressed);
  }

  static void showError(
    BuildContext context,
    String error, {
    void Function()? onPressed,
  }) {
    _showMessage(context, 'Error', error, onPressed);
  }

  static void _showMessage(
    BuildContext context,
    String title,
    String message,
    void Function()? onPressed,
  ) {
    final navigator = _rootNavigator(context);
    closeDialog(context);
    if (navigator == null) return;

    late final Route<void> route;
    route = CupertinoDialogRoute<void>(
      context: navigator.context,
      builder:
          (context) => CupertinoAlertDialog(
            title: Text(title, style: titleStyle(context)),
            content: Text(message, style: messageStyle(context)),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                child: Text('OK', style: actionStyle(context, bold: true)),
                onPressed: () {
                  _dismiss(route);
                  onPressed?.call();
                },
              ),
            ],
          ),
    );
    navigator.push(route);
  }

  /// Asks a yes/no question. Resolves to `true` only when the confirm action
  /// is tapped; Cancel (or the dialog going away) resolves to `false`.
  static Future<bool> showConfirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    bool destructive = false,
  }) async {
    final navigator = _rootNavigator(context);
    if (navigator == null) return false;

    late final Route<bool> route;
    route = CupertinoDialogRoute<bool>(
      context: navigator.context,
      builder:
          (context) => CupertinoAlertDialog(
            title: Text(title, style: titleStyle(context)),
            content: Text(message, style: messageStyle(context)),
            actions: [
              CupertinoDialogAction(
                child: Text('Cancel', style: actionStyle(context)),
                onPressed: () => _dismiss(route, false),
              ),
              CupertinoDialogAction(
                isDefaultAction: !destructive,
                isDestructiveAction: destructive,
                child: Text(
                  confirmLabel,
                  style: actionStyle(
                    context,
                    bold: true,
                    destructive: destructive,
                  ),
                ),
                onPressed: () => _dismiss(route, true),
              ),
            ],
          ),
    );
    return await navigator.push(route) ?? false;
  }

  /// Shows a Cupertino action sheet with a Cancel button. Resolves to the
  /// tapped action's value, or `null` when cancelled or dismissed.
  static Future<T?> showActionSheet<T>(
    BuildContext context, {
    String? title,
    required List<SheetAction<T>> actions,
  }) {
    final navigator = _rootNavigator(context);
    if (navigator == null) return Future.value(null);

    late final Route<T> route;
    route = CupertinoModalPopupRoute<T>(
      builder:
          (context) => CupertinoActionSheet(
            title:
                title == null
                    ? null
                    : Text(title, style: messageStyle(context)),
            actions: [
              for (final (label, isDestructive, value) in actions)
                CupertinoActionSheetAction(
                  isDestructiveAction: isDestructive,
                  onPressed: () => _dismiss(route, value),
                  child: Text(
                    label,
                    style: actionStyle(context, destructive: isDestructive),
                  ),
                ),
            ],
            cancelButton: CupertinoActionSheetAction(
              isDefaultAction: true,
              onPressed: () => _dismiss(route),
              child: Text('Cancel', style: actionStyle(context, bold: true)),
            ),
          ),
    );
    return navigator.push(route);
  }

  /// Shows a short, non-modal message that disappears after about 2.5s.
  static void showToast(BuildContext context, String message) {
    Toast.show(context, message);
  }

  /// Closes [route] with [result]: animated when it is on top, removed in
  /// place otherwise. Never touches any other route.
  static void _dismiss<T>(Route<T> route, [T? result]) {
    if (!route.isActive) return;
    final navigator = route.navigator;
    if (navigator == null) return;
    if (route.isCurrent) {
      navigator.pop<T>(result);
    } else {
      navigator.removeRoute<T>(route, result);
    }
  }
}
