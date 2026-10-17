import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/parse.dart';

void main() {
  group('parseAmount', () {
    test('numbers', () {
      expect(parseAmount(12), 12.0);
      expect(parseAmount(12.5), 12.5);
      expect(parseAmount(0), 0.0);
    });
    test('strings', () {
      expect(parseAmount('1500.75'), 1500.75);
      expect(parseAmount(' 42 '), 42.0);
      expect(parseAmount('999999999999.99'), 999999999999.99);
    });
    test('null, garbage and non-finite fall back to 0.0', () {
      expect(parseAmount(null), 0.0);
      expect(parseAmount(''), 0.0);
      expect(parseAmount('abc'), 0.0);
      expect(parseAmount('NaN'), 0.0);
      expect(parseAmount(double.infinity), 0.0);
      expect(parseAmount(<String, dynamic>{}), 0.0);
    });
  });

  group('parseDate', () {
    test('null returns null', () {
      expect(parseDate(null), isNull);
    });
    test('UTC timestamp string is returned in local time', () {
      final d = parseDate('2026-10-17T08:30:00+00:00')!;
      expect(d.isUtc, isFalse);
      expect(d.isAtSameMomentAs(DateTime.utc(2026, 10, 17, 8, 30)), isTrue);
    });
    test('date-only string is local midnight of that day', () {
      final d = parseDate('2026-12-31')!;
      expect(d.isUtc, isFalse);
      expect([d.year, d.month, d.day, d.hour], [2026, 12, 31, 0]);
    });
    test('DateTime is converted to local', () {
      final d = parseDate(DateTime.utc(2026, 1, 1))!;
      expect(d.isUtc, isFalse);
    });
    test('invalid input throws FormatException', () {
      expect(() => parseDate('not a date'), throwsFormatException);
      expect(() => parseDate(123), throwsFormatException);
    });
    test('parseRequiredDate throws on null', () {
      expect(() => parseRequiredDate(null), throwsFormatException);
      expect(parseRequiredDate('2026-10-17').day, 17);
    });
  });

  group('toDbTimestamp', () {
    test('is UTC ISO 8601', () {
      final local = DateTime(2026, 10, 17, 9, 15);
      final s = toDbTimestamp(local);
      expect(s.endsWith('Z'), isTrue);
      expect(DateTime.parse(s), local.toUtc());
    });
    test('round-trips through parseDate', () {
      final local = DateTime(2026, 3, 29, 1, 30, 15, 250);
      expect(parseDate(toDbTimestamp(local)), local);
    });
  });

  group('toDbDate', () {
    test('formats yyyy-MM-dd with padding', () {
      expect(toDbDate(DateTime(2026, 1, 5)), '2026-01-05');
      expect(toDbDate(DateTime(2026, 12, 31, 23, 59)), '2026-12-31');
    });
    test('round-trips through parseDate', () {
      expect(toDbDate(parseDate('2027-02-28')!), '2027-02-28');
    });
  });
}
