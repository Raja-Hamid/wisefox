@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/utils/avatar_url.dart';

import '../helpers/live_supabase.dart';

/// A valid 1x1 transparent PNG.
final _png = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  ),
);

/// Not a decodable image, but JPEG magic bytes and type are all storage
/// checks.
final _jpeg = Uint8List.fromList([
  0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, //
  0xFF, 0xD9,
]);

/// Runs [sql] against the local database and returns the text result.
Future<String> _sql(String sql) async {
  const url = 'postgresql://postgres:postgres@127.0.0.1:55322/postgres';
  ProcessResult result;
  try {
    result = await Process.run('psql', [url, '-tAc', sql]);
  } on ProcessException {
    result = await Process.run('docker', [
      'exec',
      'supabase_db_wisefox',
      'psql',
      '-U',
      'postgres',
      '-tAc',
      sql,
    ]);
  }
  if (result.exitCode != 0) fail('psql failed: ${result.stderr}');
  return (result.stdout as String).trim();
}

/// Waits for the next result (success or failure) of [operation].
Future<ProfileAction> _result(ProfileBloc bloc, ProfileOperation operation) =>
    bloc.stream
        .map((s) => s.action)
        .firstWhere(
          (a) => a != null && !a.isPending && a.operation == operation,
        )
        .then((a) => a!)
        .timeout(const Duration(seconds: 20));

void main() {
  late SupabaseClient client;
  late String uid;

  setUpAll(() async {
    client = await signIn('demo@wisefox.test', 'password123');
    uid = client.auth.currentUser!.id;
    await di.reset();
    await init(client: client);
  });

  tearDownAll(() async {
    // Leave the demo user without a photo even if a step failed.
    await di<ProfileRemoteDataSource>().removeAvatar();
    await di.reset();
    await client.dispose();
  });

  test('demo uploads a photo through ProfileBloc, Home gets the same URL, '
      'a replacement removes the old file, then removes it', () async {
    final profileBloc = di<ProfileBloc>();
    final dashboardBloc = di<DashboardBloc>();
    addTearDown(profileBloc.close);
    addTearDown(dashboardBloc.close);

    Future<List<String>> objectNames() async =>
        (await client.storage
            .from('avatars')
            .list(path: uid)).map((f) => f.name).toList();

    profileBloc.add(const ProfileStarted());
    await profileBloc.stream.firstWhere((s) => s.hasProfile);

    // Upload.
    final uploaded = _result(profileBloc, ProfileOperation.changeAvatar);
    profileBloc.add(AvatarChanged(bytes: _png, contentType: 'image/png'));
    final action = await uploaded;
    expect(action.isSuccess, isTrue, reason: action.message);

    final profile = profileBloc.state.profile!;
    final pngPath = profile.avatarPath!;
    expect(pngPath, matches(RegExp('^$uid/avatar-\\d+\\.png\$')));

    // The object is in avatars/<uid>/ and avatar_path is saved.
    expect(await objectNames(), [pngPath.substring(uid.length + 1)]);
    expect(
      await _sql(
        "select string_agg(name, ',') from storage.objects "
        "where bucket_id = 'avatars' and name like '$uid/%'",
      ),
      pngPath,
    );
    expect(
      await _sql("select avatar_path from public.profiles where id = '$uid'"),
      pngPath,
    );

    // The public URL is the path itself, with no version query.
    final url = avatarUrlOf(profile)!;
    expect(url, endsWith('/storage/v1/object/public/avatars/$pngPath'));
    final response = await http.get(Uri.parse(url));
    expect(response.statusCode, 200);
    expect(response.bodyBytes, _png);

    // Home's user (from the dashboard fetch) carries the same path, so it
    // builds the same URL.
    dashboardBloc.add(const DashboardStarted());
    final dashboard = await dashboardBloc.stream
        .firstWhere((s) => s.status == DashboardStatus.ready)
        .timeout(const Duration(seconds: 20));
    expect(dashboard.user!.avatarPath, pngPath);
    expect(avatarUrlOf(dashboard.user), url);

    // A name change bumps updated_at but keeps the avatar URL, so the shown
    // photo does not reload.
    final original = profile;
    final renamed = _result(profileBloc, ProfileOperation.updateProfile);
    profileBloc.add(
      ProfileUpdated(
        firstName: '${original.firstName}x',
        lastName: original.lastName ?? '',
      ),
    );
    expect((await renamed).isSuccess, isTrue);
    expect(profileBloc.state.profile!.updatedAt, isNot(original.updatedAt));
    expect(avatarUrlOf(profileBloc.state.profile), url);
    final restored = _result(profileBloc, ProfileOperation.updateProfile);
    profileBloc.add(
      ProfileUpdated(
        firstName: original.firstName ?? '',
        lastName: original.lastName ?? '',
      ),
    );
    expect((await restored).isSuccess, isTrue);

    // Replace it with a JPEG: a new object and URL, and the PNG is gone.
    final replaced = _result(profileBloc, ProfileOperation.changeAvatar);
    profileBloc.add(AvatarChanged(bytes: _jpeg, contentType: 'image/jpeg'));
    expect((await replaced).isSuccess, isTrue);
    final jpgPath = profileBloc.state.profile!.avatarPath!;
    expect(jpgPath, matches(RegExp('^$uid/avatar-\\d+\\.jpg\$')));
    expect(await objectNames(), [jpgPath.substring(uid.length + 1)]);
    expect(
      await _sql("select avatar_path from public.profiles where id = '$uid'"),
      jpgPath,
    );
    final jpgUrl = avatarUrlOf(profileBloc.state.profile)!;
    expect(jpgUrl, isNot(url));
    final jpgResponse = await http.get(Uri.parse(jpgUrl));
    expect(jpgResponse.statusCode, 200);
    expect(jpgResponse.bodyBytes, _jpeg);
    expect((await http.get(Uri.parse(url))).statusCode, isNot(200));

    // And back to a PNG: an earlier extension again, still a new name.
    final again = _result(profileBloc, ProfileOperation.changeAvatar);
    profileBloc.add(AvatarChanged(bytes: _png, contentType: 'image/png'));
    expect((await again).isSuccess, isTrue);
    final secondPath = profileBloc.state.profile!.avatarPath!;
    expect(secondPath, isNot(pngPath));
    expect(await objectNames(), [secondPath.substring(uid.length + 1)]);

    // Remove.
    final removed = _result(profileBloc, ProfileOperation.removeAvatar);
    profileBloc.add(const AvatarRemoved());
    expect((await removed).isSuccess, isTrue);
    expect(profileBloc.state.profile!.avatarPath, isNull);
    expect(await objectNames(), isEmpty);
    expect(
      await _sql("select avatar_path from public.profiles where id = '$uid'"),
      '',
    );
    expect((await http.get(Uri.parse(jpgUrl))).statusCode, isNot(200));
  });
}
