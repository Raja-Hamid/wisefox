import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/profile/data/models/profile_model.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';

void main() {
  group('ProfileModel.fromSupabase', () {
    test('maps every column', () {
      final model = ProfileModel.fromSupabase(
        userData: {
          'id': 'u1',
          'email': 'a@b.test',
          'first_name': 'Demo',
          'last_name': 'Fox',
          'avatar_path': 'u1/avatar.png',
          'currency': 'USD',
          'updated_at': '2026-10-17T10:00:00+00:00',
        },
      );

      expect(model.id, 'u1');
      expect(model.email, 'a@b.test');
      expect(model.firstName, 'Demo');
      expect(model.lastName, 'Fox');
      expect(model.fullName, 'Demo Fox');
      expect(model.avatarPath, 'u1/avatar.png');
      expect(model.currency, 'USD');
      expect(model.updatedAt, DateTime.utc(2026, 10, 17, 10).toLocal());
      expect(model.updatedAt!.isUtc, isFalse);
    });

    test('null names never produce "null null"', () {
      final model = ProfileModel.fromSupabase(
        userData: {
          'id': 'u1',
          'email': 'a@b.test',
          'first_name': null,
          'last_name': null,
          'avatar_path': null,
          'currency': 'PKR',
          'updated_at': null,
        },
      );

      expect(model.firstName, isNull);
      expect(model.lastName, isNull);
      expect(model.fullName, '');
      expect(model.avatarPath, isNull);
      expect(model.updatedAt, isNull);
    });

    test('only one name present', () {
      final model = ProfileModel.fromSupabase(
        userData: {'id': 'u1', 'first_name': 'Demo'},
      );
      expect(model.fullName, 'Demo');
    });

    test('unparsable updated_at throws FormatException', () {
      expect(
        () => ProfileModel.fromSupabase(
          userData: {'id': 'u1', 'updated_at': 'not a date'},
        ),
        throwsFormatException,
      );
    });

    test('columns names every field the model reads', () {
      expect(
        ProfileModel.columns.split(','),
        unorderedEquals([
          'id',
          'email',
          'first_name',
          'last_name',
          'avatar_path',
          'currency',
          'updated_at',
        ]),
      );
    });
  });

  test('toEntity keeps every field and equals an equivalent entity', () {
    final updatedAt = DateTime(2026, 10, 17);
    final model = ProfileModel(
      id: 'u1',
      email: 'a@b.test',
      firstName: 'Demo',
      lastName: 'Fox',
      avatarPath: 'u1/avatar.png',
      currency: 'USD',
      updatedAt: updatedAt,
    );

    expect(
      model.toEntity(),
      ProfileEntity(
        id: 'u1',
        email: 'a@b.test',
        firstName: 'Demo',
        lastName: 'Fox',
        avatarPath: 'u1/avatar.png',
        currency: 'USD',
        updatedAt: updatedAt,
      ),
    );
  });

  test('ProfileEntity.copyWith replaces only the given fields', () {
    const entity = ProfileEntity(id: 'u1', firstName: 'A', currency: 'PKR');
    final copy = entity.copyWith(currency: 'USD', avatarPath: 'u1/a.png');
    expect(copy.id, 'u1');
    expect(copy.firstName, 'A');
    expect(copy.currency, 'USD');
    expect(copy.avatarPath, 'u1/a.png');
    expect(copy, isNot(entity));
  });
}
