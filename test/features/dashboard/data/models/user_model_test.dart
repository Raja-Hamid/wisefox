import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/data/models/user_model.dart';

void main() {
  test('reads the avatar path and the updated_at version stamp', () {
    final user = UserModel.fromSupabase(
      userData: {
        'id': 'u1',
        'email': 'a@b.com',
        'first_name': 'Ada',
        'last_name': null,
        'avatar_path': 'u1/avatar.jpg',
        'currency': 'USD',
        'updated_at': '2026-10-18T12:00:00.123+00:00',
      },
    );
    expect(user.avatarPath, 'u1/avatar.jpg');
    expect(user.currency, 'USD');
    expect(user.updatedAt!.toUtc(), DateTime.utc(2026, 10, 18, 12, 0, 0, 123));
  });

  test('a missing updated_at stays null', () {
    final user = UserModel.fromSupabase(userData: {'id': 'u1'});
    expect(user.updatedAt, isNull);
    expect(user.avatarPath, isNull);
  });
}
