/// Helpers for reading values coming from Supabase rows and writing values
/// back in the format the database expects.
library;

/// Reads a numeric column. PostgREST returns `numeric` as a number or, for
/// large/precise values, a string. Returns `0.0` for null, unparsable or
/// non-finite input.
double parseAmount(dynamic value) {
  double? result;
  if (value is num) {
    result = value.toDouble();
  } else if (value is String) {
    result = double.tryParse(value.trim());
  }
  if (result == null || !result.isFinite) return 0.0;
  return result;
}

/// Reads a `timestamptz` or `date` column and returns it in local time.
///
/// * `null` returns `null`.
/// * A [DateTime] is returned in local time.
/// * A string is parsed with [DateTime.parse]. A date-only string such as
///   `2026-10-17` becomes local midnight of that day (no time-zone shift).
/// * Anything else, or an unparsable string, throws a [FormatException]
///   (which `guardRemote` reports as unexpected data).
DateTime? parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value.toLocal();
  if (value is String) return DateTime.parse(value.trim()).toLocal();
  throw FormatException('Expected a date string, got ${value.runtimeType}');
}

/// Like [parseDate] but for non-null columns: throws a [FormatException] when
/// [value] is null.
DateTime parseRequiredDate(dynamic value) {
  final date = parseDate(value);
  if (date == null) throw const FormatException('Missing date value');
  return date;
}

/// Formats a moment for a `timestamptz` column (incomes, spendings):
/// UTC ISO 8601, e.g. `2026-10-17T08:30:00.000Z`.
String toDbTimestamp(DateTime value) => value.toUtc().toIso8601String();

/// Formats a calendar day for a `date` column (`savings.deadline` only):
/// `yyyy-MM-dd`, taken from [value]'s own (local) fields with no time-zone
/// conversion.
String toDbDate(DateTime value) {
  final y = value.year.toString().padLeft(4, '0');
  final m = value.month.toString().padLeft(2, '0');
  final d = value.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}
