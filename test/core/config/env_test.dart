import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/config/env.dart';

void main() {
  test('Env.validate matches whether the dart-defines were passed', () {
    if (Env.supabaseUrl.isEmpty || Env.supabaseAnonKey.isEmpty) {
      expect(
        Env.validate,
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('--dart-define-from-file'),
          ),
        ),
      );
    } else {
      expect(Env.validate, returnsNormally);
    }
  });
}
