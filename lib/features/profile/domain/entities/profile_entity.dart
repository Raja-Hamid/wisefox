import 'package:wisefox/core/common/entities/user_entity.dart';

class ProfileEntity extends UserEntity {
  /// Last time the `profiles` row changed. Also used as the cache-busting
  /// version of the avatar URL.
  final DateTime? updatedAt;

  /// Only carried by the change-password form (via `UpdatePasswordRequested`).
  /// Never read from or written to the `profiles` table.
  final String? password;

  const ProfileEntity({
    super.id,
    super.email,
    super.firstName,
    super.lastName,
    super.avatarPath,
    super.currency,
    this.updatedAt,
    this.password,
  });

  ProfileEntity copyWith({
    String? id,
    String? email,
    String? firstName,
    String? lastName,
    String? avatarPath,
    String? currency,
    DateTime? updatedAt,
    String? password,
  }) {
    return ProfileEntity(
      id: id ?? this.id,
      email: email ?? this.email,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      avatarPath: avatarPath ?? this.avatarPath,
      currency: currency ?? this.currency,
      updatedAt: updatedAt ?? this.updatedAt,
      password: password ?? this.password,
    );
  }

  @override
  List<Object?> get props => [...super.props, updatedAt, password];
}
