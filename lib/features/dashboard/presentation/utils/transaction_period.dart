/// The period filter on the Transactions tab. Periods are calendar based, in
/// local time, relative to "now".
enum TransactionPeriod { thisMonth, lastMonth, last3Months, thisYear, all }

extension TransactionPeriodX on TransactionPeriod {
  String get label {
    switch (this) {
      case TransactionPeriod.thisMonth:
        return 'This month';
      case TransactionPeriod.lastMonth:
        return 'Last month';
      case TransactionPeriod.last3Months:
        return 'Last 3 months';
      case TransactionPeriod.thisYear:
        return 'This year';
      case TransactionPeriod.all:
        return 'All';
    }
  }

  /// Whether [date] falls in this period as seen from [now].
  ///
  /// "Last 3 months" is the current calendar month plus the two before it.
  bool contains(DateTime date, DateTime now) {
    final d = date.toLocal();
    final n = now.toLocal();
    switch (this) {
      case TransactionPeriod.thisMonth:
        return d.year == n.year && d.month == n.month;
      case TransactionPeriod.lastMonth:
        final start = DateTime(n.year, n.month - 1);
        final end = DateTime(n.year, n.month);
        return !d.isBefore(start) && d.isBefore(end);
      case TransactionPeriod.last3Months:
        final start = DateTime(n.year, n.month - 2);
        final end = DateTime(n.year, n.month + 1);
        return !d.isBefore(start) && d.isBefore(end);
      case TransactionPeriod.thisYear:
        return d.year == n.year;
      case TransactionPeriod.all:
        return true;
    }
  }
}
