import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:wisefox/features/profile/data/models/profile_model.dart';

const _uid = 'u1';

/// Every call the fakes saw, in order, e.g. `upload u1/avatar-5.jpg`.
typedef Log = List<String>;

/// An in-memory avatars bucket. A `fail*` flag makes that call throw.
class _FakeBucket extends Fake implements StorageFileApi {
  final Log log;
  final Set<String> objects;
  bool failUpload = false;
  bool failList = false;
  bool failRemove = false;

  _FakeBucket(this.log, Iterable<String> initial) : objects = {...initial};

  @override
  Future<String> uploadBinary(
    String path,
    Uint8List data, {
    FileOptions fileOptions = const FileOptions(),
    int? retryAttempts,
    StorageRetryController? retryController,
  }) async {
    log.add('upload $path');
    if (failUpload) throw const StorageException('upload failed');
    objects.add(path);
    return path;
  }

  @override
  Future<List<FileObject>> list({
    String? path,
    SearchOptions searchOptions = const SearchOptions(),
  }) async {
    log.add('list $path');
    if (failList) throw const StorageException('list failed');
    return [
      for (final object in objects)
        if (object.startsWith('$path/'))
          FileObject(
            name: object.substring(path!.length + 1),
            bucketId: 'avatars',
            owner: _uid,
            id: object,
            updatedAt: null,
            createdAt: null,
            lastAccessedAt: null,
            metadata: null,
            buckets: null,
          ),
    ];
  }

  @override
  Future<List<FileObject>> remove(List<String> paths) async {
    log.add('remove ${paths.join(',')}');
    if (failRemove) throw const StorageException('remove failed');
    objects.removeAll(paths);
    return const [];
  }
}

class _FakeStorage extends Fake implements SupabaseStorageClient {
  final _FakeBucket bucket;

  _FakeStorage(this.bucket);

  @override
  StorageFileApi from(String id) {
    expect(id, 'avatars');
    return bucket;
  }
}

class _FakeUser extends Fake implements User {
  @override
  String get id => _uid;
}

class _FakeAuth extends Fake implements GoTrueClient {
  final Log log;
  final bool failSignOut;

  _FakeAuth(this.log, {this.failSignOut = false});

  @override
  User? get currentUser => _FakeUser();

  @override
  Future<void> signOut({SignOutScope scope = SignOutScope.local}) async {
    log.add('signOut');
    if (failSignOut) throw const AuthException('offline');
  }
}

/// An awaitable stand-in for the builder `rpc` returns.
class _FakeRpc<T> extends Fake implements PostgrestFilterBuilder<T> {
  final Future<T> _future;

  _FakeRpc(this._future);

  @override
  Future<R> then<R>(
    FutureOr<R> Function(T value) onValue, {
    Function? onError,
  }) => _future.then(onValue, onError: onError);
}

class _FakeClient extends Fake implements SupabaseClient {
  final Log log;
  final _FakeBucket bucket;
  bool failRpc = false;
  bool failSignOut = false;

  _FakeClient(this.log, this.bucket);

  @override
  GoTrueClient get auth => _FakeAuth(log, failSignOut: failSignOut);

  @override
  SupabaseStorageClient get storage => _FakeStorage(bucket);

  @override
  PostgrestFilterBuilder<T> rpc<T>(
    String fn, {
    Map<String, dynamic>? params,
    get = false,
  }) {
    log.add('rpc $fn');
    return _FakeRpc<T>(
      failRpc
          ? Future<T>.error(
            const PostgrestException(message: 'boom', code: '08006'),
          )
          : Future<T>.value(null as T),
    );
  }
}

/// The real data source, with the `profiles` update replaced by an
/// in-memory row so storage and the row can be checked together.
class _TestDataSource extends ProfileRemoteDataSourceImpl {
  final Log log;
  String? avatarPath;
  bool failSetPath = false;

  _TestDataSource(_FakeClient client, {this.avatarPath})
    : log = client.log,
      super(
        supabaseClient: client,
        now: () => DateTime.fromMillisecondsSinceEpoch(5000),
      );

  @override
  Future<ProfileModel> setAvatarPath({String? path}) async {
    log.add('setAvatarPath $path');
    if (failSetPath) throw ServerException(message: 'Could not save');
    avatarPath = path;
    return ProfileModel(id: _uid, avatarPath: path);
  }
}

void main() {
  final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
  const newPath = '$_uid/avatar-5000.jpg';

  late Log log;

  ({_FakeBucket bucket, _FakeClient client, _TestDataSource ds}) setUpWith({
    List<String> objects = const [],
    String? avatarPath,
  }) {
    log = [];
    final bucket = _FakeBucket(log, objects);
    final client = _FakeClient(log, bucket);
    return (
      bucket: bucket,
      client: client,
      ds: _TestDataSource(client, avatarPath: avatarPath),
    );
  }

  group('uploadAvatar', () {
    test('uploads under a new name, saves the path, then removes the old '
        'files', () async {
      final s = setUpWith(
        objects: ['$_uid/avatar.png', '$_uid/avatar-1000.jpg'],
        avatarPath: '$_uid/avatar-1000.jpg',
      );

      final saved = await s.ds.uploadAvatar(
        bytes: bytes,
        contentType: 'image/jpeg',
      );

      expect(saved.avatarPath, newPath);
      expect(s.ds.avatarPath, newPath);
      expect(s.bucket.objects, {newPath});
      expect(log, [
        'upload $newPath',
        'setAvatarPath $newPath',
        'list $_uid',
        'remove $_uid/avatar.png,$_uid/avatar-1000.jpg',
      ]);
    });

    test('a png gets a .png name', () async {
      final s = setUpWith();
      final saved = await s.ds.uploadAvatar(
        bytes: bytes,
        contentType: 'image/png',
      );
      expect(saved.avatarPath, '$_uid/avatar-5000.png');
    });

    test('when saving the path fails, the new object is removed and the old '
        'photo is untouched', () async {
      final s = setUpWith(
        objects: ['$_uid/avatar-1000.jpg'],
        avatarPath: '$_uid/avatar-1000.jpg',
      )..ds.failSetPath = true;

      await expectLater(
        s.ds.uploadAvatar(bytes: bytes, contentType: 'image/jpeg'),
        throwsA(isA<ServerException>()),
      );

      expect(s.ds.avatarPath, '$_uid/avatar-1000.jpg');
      expect(s.bucket.objects, {'$_uid/avatar-1000.jpg'});
      expect(log, [
        'upload $newPath',
        'setAvatarPath $newPath',
        'remove $newPath',
      ]);
    });

    test('a failed cleanup of the old files still succeeds', () async {
      final s = setUpWith(
        objects: ['$_uid/avatar.png'],
        avatarPath: '$_uid/avatar.png',
      )..bucket.failRemove = true;

      final saved = await s.ds.uploadAvatar(
        bytes: bytes,
        contentType: 'image/jpeg',
      );

      expect(saved.avatarPath, newPath);
      expect(s.ds.avatarPath, newPath);
      // The orphan stays until the next upload or removal.
      expect(s.bucket.objects, {'$_uid/avatar.png', newPath});
    });

    test('a failed listing during cleanup still succeeds', () async {
      final s = setUpWith(objects: ['$_uid/avatar.png'])
        ..bucket.failList = true;
      final saved = await s.ds.uploadAvatar(
        bytes: bytes,
        contentType: 'image/jpeg',
      );
      expect(saved.avatarPath, newPath);
    });

    test('a failed upload changes nothing', () async {
      final s = setUpWith(
        objects: ['$_uid/avatar.png'],
        avatarPath: '$_uid/avatar.png',
      )..bucket.failUpload = true;

      await expectLater(
        s.ds.uploadAvatar(bytes: bytes, contentType: 'image/jpeg'),
        throwsA(isA<ServerException>()),
      );
      expect(s.ds.avatarPath, '$_uid/avatar.png');
      expect(s.bucket.objects, {'$_uid/avatar.png'});
      expect(log, ['upload $newPath']);
    });

    test('refuses other image types before touching storage', () async {
      final s = setUpWith();
      await expectLater(
        s.ds.uploadAvatar(bytes: bytes, contentType: 'image/gif'),
        throwsA(isA<ServerException>()),
      );
      expect(log, isEmpty);
    });
  });

  group('removeAvatar', () {
    test('clears the path, then removes the files', () async {
      final s = setUpWith(
        objects: ['$_uid/avatar-1000.jpg'],
        avatarPath: '$_uid/avatar-1000.jpg',
      );

      final saved = await s.ds.removeAvatar();

      expect(saved.avatarPath, isNull);
      expect(s.bucket.objects, isEmpty);
      expect(log, [
        'setAvatarPath null',
        'list $_uid',
        'remove $_uid/avatar-1000.jpg',
      ]);
    });

    test('a failed path update removes nothing', () async {
      final s = setUpWith(
        objects: ['$_uid/avatar-1000.jpg'],
        avatarPath: '$_uid/avatar-1000.jpg',
      )..ds.failSetPath = true;

      await expectLater(s.ds.removeAvatar(), throwsA(isA<ServerException>()));
      expect(s.ds.avatarPath, '$_uid/avatar-1000.jpg');
      expect(s.bucket.objects, {'$_uid/avatar-1000.jpg'});
      expect(log, ['setAvatarPath null']);
    });

    test(
      'a failed file removal still succeeds with the path cleared',
      () async {
        final s = setUpWith(
          objects: ['$_uid/avatar-1000.jpg'],
          avatarPath: '$_uid/avatar-1000.jpg',
        )..bucket.failRemove = true;

        final saved = await s.ds.removeAvatar();

        expect(saved.avatarPath, isNull);
        expect(s.ds.avatarPath, isNull);
        // The orphan stays until the next upload or the account deletion.
        expect(s.bucket.objects, {'$_uid/avatar-1000.jpg'});
      },
    );
  });

  group('deleteAccount', () {
    test(
      'clears the path, removes the files, calls the RPC, signs out',
      () async {
        final s = setUpWith(
          objects: ['$_uid/avatar-1000.jpg'],
          avatarPath: '$_uid/avatar-1000.jpg',
        );

        await s.ds.deleteAccount();

        expect(s.bucket.objects, isEmpty);
        expect(log, [
          'setAvatarPath null',
          'list $_uid',
          'remove $_uid/avatar-1000.jpg',
          'rpc delete_my_account',
          'signOut',
        ]);
      },
    );

    test(
      'a failed RPC leaves no avatar_path pointing at a removed file',
      () async {
        final s = setUpWith(
          objects: ['$_uid/avatar-1000.jpg'],
          avatarPath: '$_uid/avatar-1000.jpg',
        )..client.failRpc = true;

        await expectLater(
          s.ds.deleteAccount(),
          throwsA(isA<ServerException>()),
        );

        expect(s.ds.avatarPath, isNull);
        expect(s.bucket.objects, isEmpty);
        expect(log, isNot(contains('signOut')));
      },
    );

    test(
      'a failed file removal leaves the path cleared and skips the RPC',
      () async {
        final s = setUpWith(
          objects: ['$_uid/avatar-1000.jpg'],
          avatarPath: '$_uid/avatar-1000.jpg',
        )..bucket.failRemove = true;

        await expectLater(
          s.ds.deleteAccount(),
          throwsA(isA<ServerException>()),
        );

        // The file survives, unreferenced; a retry removes it.
        expect(s.ds.avatarPath, isNull);
        expect(log, isNot(contains('rpc delete_my_account')));
      },
    );

    test('a failed sign-out after the RPC still counts as deleted', () async {
      final s = setUpWith(
        objects: ['$_uid/avatar-1000.jpg'],
        avatarPath: '$_uid/avatar-1000.jpg',
      )..client.failSignOut = true;

      await s.ds.deleteAccount();

      expect(log.last, 'signOut');
      expect(log, contains('rpc delete_my_account'));
    });

    test('a failed path update stops before anything is removed', () async {
      final s = setUpWith(
        objects: ['$_uid/avatar-1000.jpg'],
        avatarPath: '$_uid/avatar-1000.jpg',
      )..ds.failSetPath = true;

      await expectLater(s.ds.deleteAccount(), throwsA(isA<ServerException>()));
      expect(s.bucket.objects, {'$_uid/avatar-1000.jpg'});
      expect(log, ['setAvatarPath null']);
    });
  });

  test('avatarPublicUrl adds ?v= only when a version is given', () {
    final client = SupabaseClient('http://127.0.0.1:1', 'anon');
    addTearDown(client.dispose);
    final ds = ProfileRemoteDataSourceImpl(supabaseClient: client);
    expect(
      ds.avatarPublicUrl(newPath),
      'http://127.0.0.1:1/storage/v1/object/public/avatars/$newPath',
    );
    expect(ds.avatarPublicUrl(newPath, version: 7), endsWith('$newPath?v=7'));
  });
}
