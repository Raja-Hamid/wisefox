import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/profile/data/models/profile_model.dart';

abstract interface class ProfileRemoteDataSource {
  Future<ProfileModel> fetchProfileData();

  Future<ProfileModel> updateProfile({
    required String firstName,
    required String lastName,
  });

  /// [code] is an ISO 4217 code such as `USD`.
  Future<ProfileModel> updateCurrency({required String code});

  /// Writes `profiles.avatar_path`; null clears it. Does not touch storage.
  Future<ProfileModel> setAvatarPath({String? path});

  /// Uploads to `avatars/<uid>/avatar.<ext>` (upsert), removes any other file
  /// in the folder, and stores the path. [contentType] must be
  /// `image/jpeg`, `image/png` or `image/webp`.
  Future<ProfileModel> uploadAvatar({
    required Uint8List bytes,
    required String contentType,
  });

  /// Removes every file under `avatars/<uid>/` and clears `avatar_path`.
  Future<ProfileModel> removeAvatar();

  /// Public URL of an avatar object. [version] (e.g. `updatedAt` in ms) is
  /// appended as `?v=` so a replaced image is not served from cache.
  String avatarPublicUrl(String path, {int? version});

  Future<void> updatePassword({required String password});

  /// Removes the avatar folder, calls `delete_my_account`, then signs out.
  Future<void> deleteAccount();

  Future<void> signOut();
}

class ProfileRemoteDataSourceImpl implements ProfileRemoteDataSource {
  static const avatarsBucket = 'avatars';
  static const notSignedInMessage = 'You are signed out. Please sign in again.';
  static const unsupportedImageMessage = 'Use a JPEG, PNG or WebP image';

  static const _extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
  };

  final SupabaseClient supabaseClient;

  ProfileRemoteDataSourceImpl({required this.supabaseClient});

  String get _uid {
    final id = supabaseClient.auth.currentUser?.id;
    if (id == null) throw ServerException(message: notSignedInMessage);
    return id;
  }

  StorageFileApi get _avatars => supabaseClient.storage.from(avatarsBucket);

  @override
  Future<ProfileModel> fetchProfileData() => guardRemote(() async {
    final row =
        await supabaseClient
            .from('profiles')
            .select(ProfileModel.columns)
            .eq('id', _uid)
            .single();
    return ProfileModel.fromSupabase(userData: row);
  });

  @override
  Future<ProfileModel> updateProfile({
    required String firstName,
    required String lastName,
  }) => _update({
    'first_name': _nullIfBlank(firstName),
    'last_name': _nullIfBlank(lastName),
  });

  @override
  Future<ProfileModel> updateCurrency({required String code}) =>
      _update({'currency': code.trim().toUpperCase()});

  @override
  Future<ProfileModel> setAvatarPath({String? path}) =>
      _update({'avatar_path': path});

  @override
  Future<ProfileModel> uploadAvatar({
    required Uint8List bytes,
    required String contentType,
  }) => guardRemote(() async {
    final ext = _extensions[contentType];
    if (ext == null) {
      throw ServerException(message: unsupportedImageMessage);
    }
    final uid = _uid;
    final fileName = 'avatar.$ext';
    final path = '$uid/$fileName';
    await _avatars.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );
    // A previous avatar with another extension would otherwise linger.
    final stale = (await _listAvatarFiles(uid)).where((p) => p != path);
    if (stale.isNotEmpty) await _avatars.remove(stale.toList());
    return setAvatarPath(path: path);
  });

  @override
  Future<ProfileModel> removeAvatar() => guardRemote(() async {
    await _removeAvatarFiles(_uid);
    return setAvatarPath(path: null);
  });

  @override
  String avatarPublicUrl(String path, {int? version}) {
    final url = _avatars.getPublicUrl(path);
    return version == null ? url : '$url?v=$version';
  }

  @override
  Future<void> updatePassword({required String password}) => guardRemote(
    () async {
      if (password.isEmpty) {
        throw ServerException(message: 'Password cannot be empty');
      }
      await supabaseClient.auth.updateUser(UserAttributes(password: password));
    },
  );

  @override
  Future<void> deleteAccount() => guardRemote(() async {
    // Order matters: the RPC refuses while avatars/<uid>/ still has files.
    await _removeAvatarFiles(_uid);
    await supabaseClient.rpc('delete_my_account');
    await supabaseClient.auth.signOut();
  });

  @override
  Future<void> signOut() => guardRemote(() => supabaseClient.auth.signOut());

  Future<ProfileModel> _update(Map<String, dynamic> values) =>
      guardRemote(() async {
        final row =
            await supabaseClient
                .from('profiles')
                .update(values)
                .eq('id', _uid)
                .select(ProfileModel.columns)
                .single();
        return ProfileModel.fromSupabase(userData: row);
      });

  Future<List<String>> _listAvatarFiles(String uid) async {
    final files = await _avatars.list(path: uid);
    // Folder entries have no id; only real objects can be removed.
    return [
      for (final file in files)
        if (file.id != null) '$uid/${file.name}',
    ];
  }

  Future<void> _removeAvatarFiles(String uid) async {
    final paths = await _listAvatarFiles(uid);
    if (paths.isNotEmpty) await _avatars.remove(paths);
  }

  static String? _nullIfBlank(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
