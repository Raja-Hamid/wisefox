import 'package:flutter/widgets.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/bottom_nav_bar.dart';

/// The two kinds of money movement the Transactions tab lists.
enum TransactionKind { income, spending }

extension TransactionKindLabel on TransactionKind {
  /// The [GradientSegmentedControl] value for this kind.
  String get segment => this == TransactionKind.income ? 'Income' : 'Spendings';

  static TransactionKind fromSegment(String? segment) =>
      segment == 'Spendings'
          ? TransactionKind.spending
          : TransactionKind.income;
}

/// Holds the segment (Income / Spendings) the Transactions tab shows, so
/// another tab can preselect it before switching there (Home's "Recent
/// spendings" → "See all"). [BottomNavBar] provides one per shell.
class TransactionsSegmentScope
    extends InheritedNotifier<ValueNotifier<TransactionKind>> {
  const TransactionsSegmentScope({
    super.key,
    required ValueNotifier<TransactionKind> super.notifier,
    required super.child,
  });

  /// The shell's notifier, or `null` outside a [BottomNavBar]. Does not
  /// register a dependency; listen to the notifier instead.
  static ValueNotifier<TransactionKind>? maybeOf(BuildContext context) =>
      context
          .getInheritedWidgetOfExactType<TransactionsSegmentScope>()
          ?.notifier;
}

/// Switches to the Transactions tab with the [kind] segment selected. Outside
/// a [BottomNavBar] it does nothing.
void showTransactions(BuildContext context, TransactionKind kind) {
  TransactionsSegmentScope.maybeOf(context)?.value = kind;
  switchTab(context, AppTab.transactions);
}
