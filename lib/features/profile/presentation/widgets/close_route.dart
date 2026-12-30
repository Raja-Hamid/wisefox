import 'package:flutter/widgets.dart';

/// Closes the route that [context] belongs to, and only that route.
///
/// A feedback dialog may already sit on top of it (on the same navigator),
/// so a plain `pop()` could close the dialog instead. When the route is on
/// top it is popped with its animation; otherwise it is removed in place.
void closeRoute(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  final navigator = route.navigator;
  if (navigator == null) return;
  if (route.isCurrent) {
    navigator.pop();
  } else {
    navigator.removeRoute(route);
  }
}
