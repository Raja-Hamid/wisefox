import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/presentation/utils/contribution_messages.dart';

void main() {
  group('contributionFailureMessage', () {
    test("formats the RPC's overdraw amounts in the user's currency", () {
      expect(
        contributionFailureMessage(
          'Withdrawal of 600 exceeds the saved amount of 500',
          currency: 'PKR',
        ),
        'Withdrawal of Rs. 600 exceeds the saved amount of Rs. 500',
      );
      expect(
        contributionFailureMessage(
          'Withdrawal of 1500.50 exceeds the saved amount of 1200.00',
          currency: 'USD',
        ),
        r'Withdrawal of $1,500.50 exceeds the saved amount of $1,200',
      );
    });

    test('leaves every other message alone', () {
      for (final message in [
        'Not found',
        "Can't reach the server. Check your connection and try again.",
        'Withdrawal exceeds the saved amount',
        'Withdrawal of abc exceeds the saved amount of 5',
      ]) {
        expect(contributionFailureMessage(message, currency: 'USD'), message);
      }
    });
  });
}
