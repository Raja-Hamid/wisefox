import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';

/// The public URL of [user]'s avatar. Every upload is stored under its own
/// object name, so the URL changes only when the photo does: a new photo is
/// never hidden by the image cache, and edits to other profile fields (which
/// bump `updated_at`) keep the same URL, so the shown image doesn't reload.
///
/// Null when the user has no avatar, or when no [ProfileRepository] is
/// registered (widget tests that don't set up DI), so [UserAvatar] falls back
/// to the initial.
String? avatarUrlOf(UserEntity? user) {
  final path = user?.avatarPath?.trim() ?? '';
  if (path.isEmpty || !di.isRegistered<ProfileRepository>()) return null;
  return di<ProfileRepository>().avatarPublicUrl(path);
}
