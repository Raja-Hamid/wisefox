import 'package:equatable/equatable.dart';

class UserEntity extends Equatable {
  final String? id;
  final String? firstName;
  final String? lastName;
  final String? email;

  /// Storage path of the avatar in the `avatars` bucket, e.g. `<uid>/avatar.jpg`.
  final String? avatarPath;

  /// ISO 4217 currency code, e.g. `USD`.
  final String? currency;

  /// Last time the `profiles` row changed (`updated_at`, bumped by any
  /// column). Not used for the avatar URL: each upload has its own path.
  final DateTime? updatedAt;

  const UserEntity({
    this.id,
    this.firstName,
    this.lastName,
    this.email,
    this.avatarPath,
    this.currency,
    this.updatedAt,
  });

  /// First and last name joined by a space, skipping empty or missing parts.
  /// Never yields "null"; returns an empty string when both are missing.
  String get fullName => [firstName, lastName]
      .map((part) => part?.trim() ?? '')
      .where((part) => part.isNotEmpty)
      .join(' ');

  @override
  List<Object?> get props => [
    id,
    firstName,
    lastName,
    email,
    avatarPath,
    currency,
    updatedAt,
  ];
}
