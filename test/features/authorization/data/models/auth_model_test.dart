import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/features/authorization/data/models/auth_model.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';

User _user({Map<String, dynamic>? metadata, String? email = 'a@b.co'}) => User(
  id: 'uid-1',
  appMetadata: const {},
  userMetadata: metadata,
  aud: 'authenticated',
  email: email,
  createdAt: '2026-01-01T00:00:00Z',
);

void main() {
  group('AuthModel.fromUser', () {
    test('reads id, email and names from user metadata', () {
      final model = AuthModel.fromUser(
        _user(metadata: {'first_name': 'Demo', 'last_name': 'Fox'}),
      );

      expect(model.id, 'uid-1');
      expect(model.email, 'a@b.co');
      expect(model.firstName, 'Demo');
      expect(model.lastName, 'Fox');
      expect(model.fullName, 'Demo Fox');
    });

    test('missing metadata and email become empty strings, not "null"', () {
      final model = AuthModel.fromUser(_user(metadata: null, email: null));

      expect(model.firstName, '');
      expect(model.lastName, '');
      expect(model.email, '');
      expect(model.fullName, '');
    });

    test('non-string metadata values are ignored', () {
      final model = AuthModel.fromUser(
        _user(metadata: {'first_name': 42, 'last_name': null}),
      );

      expect(model.firstName, '');
      expect(model.lastName, '');
    });
  });

  test('fromSupabase reads snake_case columns', () {
    final model = AuthModel.fromSupabase({
      'id': 'x',
      'first_name': 'A',
      'last_name': 'B',
      'email': 'e@x.io',
    });

    expect(model.toSupabase(), {
      'id': 'x',
      'first_name': 'A',
      'last_name': 'B',
      'email': 'e@x.io',
    });
  });

  test('fromEntity keeps the password and toEntity drops it', () {
    const entity = AuthEntity(email: 'e@x.io', firstName: 'A');
    final model = AuthModel.fromEntity(entity, ' pass with spaces ');

    expect(model.password, ' pass with spaces ');
    expect(model.toEntity().password, isNull);
    expect(model.toEntity(), entity);
  });
}
