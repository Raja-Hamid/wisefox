import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/utilities/parse.dart';

class UserModel extends UserEntity {
  const UserModel({
    required super.id,
    required super.email,
    required super.firstName,
    required super.lastName,
    super.avatarPath,
    super.currency,
    super.updatedAt,
  });

  /// Reads a `profiles` row.
  factory UserModel.fromSupabase({required Map<String, dynamic> userData}) {
    return UserModel(
      id: userData['id'] as String? ?? '',
      email: userData['email'] as String? ?? '',
      firstName: userData['first_name'] as String? ?? '',
      lastName: userData['last_name'] as String? ?? '',
      avatarPath: userData['avatar_path'] as String?,
      currency: userData['currency'] as String?,
      updatedAt: parseDate(userData['updated_at']),
    );
  }
}
