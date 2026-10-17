import 'package:wisefox/core/utilities/parse.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';

class ProfileModel extends ProfileEntity {
  /// Columns read from `profiles`. Every select in the datasource uses these.
  static const columns =
      'id,email,first_name,last_name,avatar_path,currency,updated_at';

  const ProfileModel({
    super.id,
    super.email,
    super.firstName,
    super.lastName,
    super.avatarPath,
    super.currency,
    super.updatedAt,
  });

  /// Maps a `profiles` row. Missing names stay null (never the string "null");
  /// use [fullName] for display.
  factory ProfileModel.fromSupabase({required Map<String, dynamic> userData}) {
    return ProfileModel(
      id: userData['id'] as String?,
      email: userData['email'] as String?,
      firstName: userData['first_name'] as String?,
      lastName: userData['last_name'] as String?,
      avatarPath: userData['avatar_path'] as String?,
      currency: userData['currency'] as String?,
      updatedAt: parseDate(userData['updated_at']),
    );
  }

  ProfileEntity toEntity() {
    return ProfileEntity(
      id: id,
      email: email,
      firstName: firstName,
      lastName: lastName,
      avatarPath: avatarPath,
      currency: currency,
      updatedAt: updatedAt,
    );
  }
}
