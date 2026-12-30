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

  /// Uploads to a new object `avatars/<uid>/avatar-<epoch ms>.<ext>`, stores
  /// its path, then removes every other file in the folder. Each upload gets
  /// its own name, so the public URL changes only when the photo does and is
  /// never served stale from a cache. [contentType] must be `image/jpeg`,
  /// `image/png` or `image/webp`.
  ///
  /// If saving the path fails, the new object is removed again and the old
  /// photo stays as it was. Removing the old files is best effort: a failure
  /// there leaves an orphan object but the upload still succeeds.
  Future<ProfileModel> uploadAvatar({
    required Uint8List bytes,
    required String contentType,
  });

  /// Removes every file under `avatars/<uid>/` and clears `avatar_path`.
  Future<ProfileModel> removeAvatar();

  /// Public URL of an avatar object. [version], when given, is appended as
  /// `?v=`. The app passes none: every upload has its own object name.
  String avatarPublicUrl(String path, {int? version});

  Future<void> updatePassword({required String password});

  /// Clears `avatar_path`, removes the avatar folder, calls
  /// `delete_my_account`, then signs out. The path is cleared first, so a
  /// failure at any later step never leaves it pointing at a removed file.
  /// Once the RPC has succeeded, a failed sign-out is ignored (the local
  /// session is dropped anyway), so a deleted account is never reported as
  /// a failed deletion.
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

  /// The clock that names uploaded avatars; fixed in tests.
  final DateTime Function() now;

  ProfileRemoteDataSourceImpl({
    required this.supabaseClient,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  String get _uid {
    final id = supabaseClient.auth.currentUser?.id;
    if (id == null) throw const ServerException(message: notSignedInMessage);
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
      throw const ServerException(message: unsupportedImageMessage);
    }
    final uid = _uid;
    final path = '$uid/avatar-${now().millisecondsSinceEpoch}.$ext';
    await _avatars.uploadBinary(
      path,
      bytes,
      // A fresh name per upload; upsert only matters for a same-ms retry.
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );
    final ProfileModel saved;
    try {
      saved = await setAvatarPath(path: path);
    } catch (_) {
      // The row still names the old photo, which is untouched.
      await _bestEffort(() => _avatars.remove([path]));
      rethrow;
    }
    // Earlier photos (and any orphan from a failed cleanup) are no longer
    // referenced.
    await _bestEffort(() async {
      final stale = (await _listAvatarFiles(uid)).where((p) => p != path);
      if (stale.isNotEmpty) await _avatars.remove(stale.toList());
    });
    return saved;
  });

  @override
  Future<ProfileModel> removeAvatar() => guardRemote(() async {
    final uid = _uid;
    // The path goes first, so a failed update leaves the photo intact. The
    // files are no longer referenced after that, so their removal is best
    // effort; any leftover goes with the next upload or the account.
    final saved = await setAvatarPath(path: null);
    await _bestEffort(() => _removeAvatarFiles(uid));
    return saved;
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
        throw const ServerException(message: 'Password cannot be empty');
      }
      await supabaseClient.auth.updateUser(UserAttributes(password: password));
    },
  );

  @override
  Future<void> deleteAccount() => guardRemote(() async {
    final uid = _uid;
    // Order matters. The path goes first, so the profile never names a file
    // that is gone if a later step fails; the RPC refuses while
    // avatars/<uid>/ still has files.
    await setAvatarPath(path: null);
    await _removeAvatarFiles(uid);
    await supabaseClient.rpc('delete_my_account');
    // The account is gone, so this is not reported as a failed deletion.
    // signOut drops the local session before it calls the server, so even a
    // failed server call (no network) still ends the session here.
    await _bestEffort(() => supabaseClient.auth.signOut());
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

  static Future<void> _bestEffort(Future<void> Function() run) async {
    try {
      await run();
    } catch (_) {}
  }

  static String? _nullIfBlank(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
