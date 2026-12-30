import 'package:flutter/widgets.dart';
import 'package:wisefox/features/dashboard/domain/services/finance_aggregator.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/bottom_nav_bar.dart';

/// A request from another tab for the Statistics tab to show the current
/// week, month or year (Home's chart "See all" asks for this week).
/// Statistics takes the request when it is built and listens for later
/// ones. A plain [ChangeNotifier], not a `ValueNotifier`, so asking for the
/// same kind twice still notifies (the user may have stepped back since).
class StatisticsPeriodRequest extends ChangeNotifier {
  StatsPeriodKind? _pending;

  /// Asks Statistics to show the [kind] period holding today.
  void request(StatsPeriodKind kind) {
    _pending = kind;
    notifyListeners();
  }

  /// The pending request, cleared once read.
  StatsPeriodKind? take() {
    final kind = _pending;
    _pending = null;
    return kind;
  }
}

/// Provides the shell's [StatisticsPeriodRequest]; [BottomNavBar] owns one.
class StatisticsPeriodScope extends InheritedWidget {
  final StatisticsPeriodRequest request;

  const StatisticsPeriodScope({
    super.key,
    required this.request,
    required super.child,
  });

  /// The shell's request, or `null` outside a [BottomNavBar]. Does not
  /// register a dependency; listen to the request instead.
  static StatisticsPeriodRequest? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StatisticsPeriodScope>()?.request;

  @override
  bool updateShouldNotify(StatisticsPeriodScope oldWidget) =>
      request != oldWidget.request;
}

/// Switches to the Statistics tab showing the current [kind] period. Outside
/// a [BottomNavBar] it does nothing.
void showStatistics(BuildContext context, StatsPeriodKind kind) {
  StatisticsPeriodScope.maybeOf(context)?.request(kind);
  switchTab(context, AppTab.statistics);
}
