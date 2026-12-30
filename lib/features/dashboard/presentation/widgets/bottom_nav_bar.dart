import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/main_transactions_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/savings_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/statistics_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/statistics_period_scope.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transactions_segment.dart';

/// The bottom tabs, in tab-bar order.
enum AppTab { home, transactions, statistics, savings }

/// Switches the bottom tab bar to [tab]. Use this (not a push) for links such
/// as Home's "See all", so the app never stacks a second copy of a tab
/// screen. Does nothing outside a [BottomNavBar].
void switchTab(BuildContext context, AppTab tab) {
  TabSwitcher.maybeOf(context)?.controller.index = tab.index;
}

/// Exposes the [BottomNavBar]'s tab controller to the screens in its tabs.
class TabSwitcher extends InheritedWidget {
  final CupertinoTabController controller;

  const TabSwitcher({
    super.key,
    required this.controller,
    required super.child,
  });

  static TabSwitcher? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TabSwitcher>();

  @override
  bool updateShouldNotify(TabSwitcher oldWidget) =>
      controller != oldWidget.controller;
}

/// The signed-in tab scaffold. Each tab has its own [CupertinoTabView]
/// navigator, so screens pushed inside a tab (Profile from Home, for
/// example) keep the tab bar. Dialogs go on the root navigator.
class BottomNavBar extends StatefulWidget {
  /// Optional, so tests can drive the tabs.
  final CupertinoTabController? controller;

  const BottomNavBar({super.key, this.controller});

  @override
  State<BottomNavBar> createState() => _BottomNavBarState();
}

class _BottomNavBarState extends State<BottomNavBar> {
  late final CupertinoTabController _controller;
  late final bool _ownsController;
  final List<GlobalKey<NavigatorState>> _tabNavigators = List.generate(
    AppTab.values.length,
    (_) => GlobalKey<NavigatorState>(),
  );

  /// The Transactions tab's segment, so Home can preselect Spendings.
  final ValueNotifier<TransactionKind> _transactionsSegment = ValueNotifier(
    TransactionKind.income,
  );

  /// Lets Home's chart open Statistics on the current week.
  final StatisticsPeriodRequest _statisticsRequest = StatisticsPeriodRequest();

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? CupertinoTabController();
    _controller.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTabChanged);
    if (_ownsController) _controller.dispose();
    _transactionsSegment.dispose();
    _statisticsRequest.dispose();
    super.dispose();
  }

  /// The tab shown before the latest tap. The scaffold updates the
  /// controller before calling `onTap`, so it can't be read from there.
  late int _shownIndex = _controller.index;

  void _onTabChanged() {
    // Defer, so a tap on the same tab still sees the old index in _onTap.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _shownIndex = _controller.index;
    });
    setState(() {});
  }

  void _onTap(int index) {
    // Tapping the tab that is already open goes back to its first screen.
    if (index == _shownIndex) {
      _tabNavigators[index].currentState?.popUntil((route) => route.isFirst);
    }
    _shownIndex = index;
  }

  /// The tab icons have no visible caption, so [label] names the tab for
  /// screen readers ("Home, Tab 1 of 4").
  Widget _buildIcon(String assetPath, int index, String label) {
    final bool isActive = _controller.index == index;
    return Semantics(
      label: label,
      child: Container(
        padding: EdgeInsets.all(10.r),
        decoration:
            isActive
                ? const BoxDecoration(
                  color: AppColors.darkBlue,
                  shape: BoxShape.circle,
                )
                : null,
        child: SvgPicture.asset(
          assetPath,
          // Not `semanticsLabel`: that makes the image its own node, and the
          // label has to merge into the tab's tappable node.
          excludeFromSemantics: true,
          width: 25.w,
          height: 25.h,
          colorFilter: ColorFilter.mode(
            isActive ? AppColors.white : AppColors.darkBlue,
            BlendMode.srcIn,
          ),
        ),
      ),
    );
  }

  Widget _tabRoot(AppTab tab) {
    switch (tab) {
      case AppTab.home:
        return const HomeScreen();
      case AppTab.transactions:
        return const MainTransactionsScreen();
      case AppTab.statistics:
        return const StatisticsScreen();
      case AppTab.savings:
        return const SavingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return TabSwitcher(
      controller: _controller,
      child: StatisticsPeriodScope(
        request: _statisticsRequest,
        child: TransactionsSegmentScope(
          notifier: _transactionsSegment,
          child: CupertinoTabScaffold(
            controller: _controller,
            tabBar: CupertinoTabBar(
              height: kToolbarHeight,
              onTap: _onTap,
              border: Border.all(color: CupertinoColors.transparent),
              backgroundColor: AppColors.white,
              items: [
                BottomNavigationBarItem(
                  icon: _buildIcon(AppAssets.home, 0, 'Home'),
                ),
                BottomNavigationBarItem(
                  icon: _buildIcon(AppAssets.emptyWallet, 1, 'Transactions'),
                ),
                BottomNavigationBarItem(
                  icon: _buildIcon(AppAssets.chartSquare, 2, 'Statistics'),
                ),
                BottomNavigationBarItem(
                  icon: _buildIcon(AppAssets.dollarCircle, 3, 'Savings'),
                ),
              ],
            ),
            tabBuilder: (context, index) {
              final tab = AppTab.values[index];
              return CupertinoTabView(
                navigatorKey: _tabNavigators[index],
                builder: (context) => _tabRoot(tab),
              );
            },
          ),
        ),
      ),
    );
  }
}
