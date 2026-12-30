import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/formatters.dart';

void main() {
  group('formatMoney', () {
    test('PKR whole amounts have no decimals', () {
      expect(formatMoney(1500), 'Rs. 1,500');
      expect(formatMoney(0), 'Rs. 0');
      expect(formatMoney(1234567), 'Rs. 1,234,567');
    });
    test('decimals only when needed', () {
      expect(formatMoney(1500.5), 'Rs. 1,500.50');
      expect(formatMoney(0.07), 'Rs. 0.07');
      expect(formatMoney(10.001), 'Rs. 10');
      expect(formatMoney(9.999), 'Rs. 10');
    });
    test('signs', () {
      expect(formatMoney(-250), '-Rs. 250');
      expect(formatMoney(250, signed: true), '+Rs. 250');
      expect(formatMoney(-250, signed: true), '-Rs. 250');
      expect(formatMoney(0, signed: true), 'Rs. 0');
      expect(formatMoney(-0.001), 'Rs. 0');
    });
    test('other currencies', () {
      expect(formatMoney(12.5, currency: 'USD'), r'$12.50');
      expect(formatMoney(3, currency: 'eur'), '€3');
      expect(formatMoney(3, currency: 'GBP', signed: true), '+£3');
      expect(formatMoney(1000, currency: 'JPY'), 'JPY 1,000');
    });
    test('non-finite becomes zero', () {
      expect(formatMoney(double.nan), 'Rs. 0');
      expect(formatMoney(double.infinity), 'Rs. 0');
    });
    test('very large amounts stay exact whole numbers', () {
      // Beyond int64 cents, `(x * 100).round()` would saturate.
      expect(formatMoney(1e17), 'Rs. 100,000,000,000,000,000');
      expect(formatMoney(1e20), 'Rs. 100,000,000,000,000,000,000');
      expect(formatMoney(-1e17), '-Rs. 100,000,000,000,000,000');
      expect(formatMoney(1e17, signed: true), '+Rs. 100,000,000,000,000,000');
      expect(formatMoney(999999999999.99), 'Rs. 999,999,999,999.99');
      expect(formatMoney(1e15), 'Rs. 1,000,000,000,000,000');
    });
  });

  test('shortDate', () {
    expect(shortDate(DateTime(2026, 3, 12, 18, 30)), '12 Mar 2026');
    expect(shortDate(DateTime(2025, 12, 1)), '1 Dec 2025');
  });

  group('relativeTime', () {
    final now = DateTime(2026, 3, 12, 15, 0);
    String rel(DateTime d) => relativeTime(d, now: now);

    test('recent', () {
      expect(rel(now), 'Just now');
      expect(rel(now.subtract(const Duration(seconds: 59))), 'Just now');
      expect(rel(now.add(const Duration(seconds: 30))), 'Just now');
      expect(rel(now.subtract(const Duration(minutes: 5))), '5m ago');
      expect(rel(now.subtract(const Duration(minutes: 59))), '59m ago');
    });
    test('same day hours', () {
      expect(rel(DateTime(2026, 3, 12, 12, 0)), '3h ago');
      expect(rel(DateTime(2026, 3, 12, 0, 1)), '14h ago');
    });
    test('calendar days', () {
      expect(rel(DateTime(2026, 3, 11, 23, 59)), 'Yesterday');
      expect(rel(DateTime(2026, 3, 11, 1, 0)), 'Yesterday');
      expect(rel(DateTime(2026, 3, 9, 20, 0)), '3 days ago');
      expect(rel(DateTime(2026, 3, 6, 9, 0)), '6 days ago');
      expect(rel(DateTime(2026, 3, 5, 9, 0)), '5 Mar 2026');
    });
    test('future beyond skew falls back to date', () {
      expect(rel(DateTime(2026, 3, 20)), '20 Mar 2026');
    });
    test('UTC input is compared in local time', () {
      final utc = now.toUtc().subtract(const Duration(minutes: 2));
      expect(rel(utc), '2m ago');
    });
  });
}
