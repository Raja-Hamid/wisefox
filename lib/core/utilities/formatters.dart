import 'package:intl/intl.dart';

/// Display symbols per ISO currency code. Unknown codes are shown as
/// `"<CODE> "`.
const Map<String, String> currencySymbols = {
  'PKR': 'Rs. ',
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'INR': '₹',
  'AED': 'AED ',
  'SAR': 'SAR ',
};

/// The display currencies offered in Settings, in the order they are listed,
/// with their names. Every code here has an entry in [currencySymbols].
const Map<String, String> currencyNames = {
  'PKR': 'Pakistani Rupee',
  'USD': 'US Dollar',
  'EUR': 'Euro',
  'GBP': 'British Pound',
  'AED': 'UAE Dirham',
  'SAR': 'Saudi Riyal',
  'INR': 'Indian Rupee',
};

final NumberFormat _whole = NumberFormat('#,##0', 'en_US');
final NumberFormat _cents = NumberFormat('#,##0.00', 'en_US');
final DateFormat _shortDate = DateFormat('d MMM y', 'en_US');

/// Above this, a double has no cent precision left (and `int` would
/// overflow), so amounts are rounded to whole units and grouped by hand.
const double _wholeUnitsFrom = 1e15;

/// Formats [amount] as money, e.g. `Rs. 1,500` or `Rs. 1,500.50`.
///
/// Decimals are shown only when the amount (rounded to cents) has any.
/// Negative amounts always get a leading `-`; with [signed], positive
/// amounts get a `+` (zero gets none).
String formatMoney(
  double amount, {
  String currency = 'PKR',
  bool signed = false,
}) {
  if (amount.isNaN || amount.isInfinite) amount = 0;
  final abs = amount.abs();
  final String number;
  final bool isZero;
  if (abs >= _wholeUnitsFrom) {
    number = _groupDigits(BigInt.from(abs.roundToDouble()).toString());
    isZero = false;
  } else {
    final cents = (abs * 100).round();
    number =
        cents % 100 == 0
            ? _whole.format(cents ~/ 100)
            : _cents.format(cents / 100);
    isZero = cents == 0;
  }
  final code = currency.toUpperCase();
  final symbol = currencySymbols[code] ?? '$code ';
  final sign =
      isZero
          ? ''
          : amount < 0
          ? '-'
          : (signed ? '+' : '');
  return '$sign$symbol$number';
}

/// `1234567` -> `1,234,567`.
String _groupDigits(String digits) {
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// e.g. `12 Mar 2026`, in local time.
String shortDate(DateTime date) => _shortDate.format(date.toLocal());

/// "Just now", "5m ago", "3h ago", "Yesterday", "3 days ago", else
/// [shortDate]. Dates in the future (beyond a minute of clock skew) also
/// fall back to [shortDate].
String relativeTime(DateTime date, {DateTime? now}) {
  final local = date.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final diff = current.difference(local);

  if (diff.isNegative) {
    return diff.inSeconds.abs() < 60 ? 'Just now' : shortDate(local);
  }
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';

  final days =
      DateTime.utc(
        current.year,
        current.month,
        current.day,
      ).difference(DateTime.utc(local.year, local.month, local.day)).inDays;
  if (days == 0) return '${diff.inHours}h ago';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  return shortDate(local);
}

/// [formatMoney] without the currency symbol ("300,000", "+1,500"), for a
/// figure that sits next to one that has it.
String plainAmount(double amount, {bool signed = false}) => formatMoney(
  amount,
  signed: signed,
).replaceFirst(currencySymbols['PKR']!, '');
