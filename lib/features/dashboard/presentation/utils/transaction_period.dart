import 'package:intl/intl.dart';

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
        return 'All time';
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

/// The entries of one local calendar [day] (midnight), with their [total].
typedef DayGroup<T> = ({DateTime day, List<T> entries, double total});

/// Splits [entries], already sorted by date, into one group per local
/// calendar day, in the order given.
List<DayGroup<T>> groupByDay<T>(
  Iterable<T> entries, {
  required DateTime Function(T entry) dateOf,
  required double Function(T entry) amountOf,
}) {
  final groups = <DayGroup<T>>[];
  DateTime? day;
  var current = <T>[];
  var total = 0.0;
  void close() {
    if (day != null) groups.add((day: day, entries: current, total: total));
  }

  for (final entry in entries) {
    final date = dateOf(entry).toLocal();
    if (day == null ||
        date.day != day.day ||
        date.month != day.month ||
        date.year != day.year) {
      close();
      day = DateTime(date.year, date.month, date.day);
      current = <T>[];
      total = 0;
    }
    current.add(entry);
    total += amountOf(entry);
  }
  close();
  return groups;
}

final DateFormat _weekdayDate = DateFormat('EEEE d MMMM', 'en_US');
final DateFormat _weekdayDateYear = DateFormat('EEEE d MMMM y', 'en_US');

/// "Today" or "Yesterday" as seen from [now], or `null` for any other day.
String? recentDayName(DateTime date, DateTime now) {
  final d = date.toLocal();
  final n = now.toLocal();
  bool isOn(DateTime day) =>
      d.year == day.year && d.month == day.month && d.day == day.day;
  if (isOn(n)) return 'Today';
  if (isOn(DateTime(n.year, n.month, n.day - 1))) return 'Yesterday';
  return null;
}

/// A day header: "Today", "Yesterday", "Monday 28 December", or
/// "Sunday 28 December 2025" when it is not in [now]'s year.
String dayHeading(DateTime date, DateTime now) {
  final d = date.toLocal();
  return recentDayName(d, now) ??
      (d.year == now.toLocal().year ? _weekdayDate : _weekdayDateYear).format(
        d,
      );
}
