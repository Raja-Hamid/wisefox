import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/errors/failures.dart';

void main() {
  group('Failure.displayMessage', () {
    test('keeps a clean message, trimmed', () {
      expect(const Failure(' Offline ').displayMessage, 'Offline');
    });

    test('replaces blank or raw-object messages with the generic one', () {
      for (final raw in ['', '   ', "Instance of 'PostgrestException'"]) {
        expect(Failure(raw).displayMessage, Failure.genericMessage);
      }
    });

    test('the default message is the generic one', () {
      expect(const Failure().displayMessage, Failure.genericMessage);
    });
  });
}
