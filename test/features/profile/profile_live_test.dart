@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';

import '../../helpers/live_supabase.dart';

const _password = 'password123';

/// A valid 1x1 transparent PNG.
final _png = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  ),
);

void main() {
  final clients = <SupabaseClient>[];

  Future<SupabaseClient> track(Future<SupabaseClient> client) async {
    final c = await client;
    clients.add(c);
    return c;
  }

  tearDown(() async {
    for (final c in clients) {
      await c.dispose();
    }
    clients.clear();
  });

  group('as second@wisefox.test', () {
    late SupabaseClient client;
    late ProfileRemoteDataSourceImpl ds;

    setUp(() async {
      client = await track(signIn('second@wisefox.test', _password));
      ds = ProfileRemoteDataSourceImpl(supabaseClient: client);
    });

    test('name and currency round-trip, then restore', () async {
      final original = await ds.fetchProfileData();
      expect(original.id, client.auth.currentUser!.id);

      try {
        final renamed = await ds.updateProfile(
          firstName: '  Zoë ',
          lastName: 'Ångström',
        );
        expect(renamed.firstName, 'Zoë');
        expect(renamed.lastName, 'Ångström');
        expect(renamed.fullName, 'Zoë Ångström');

        final withCurrency = await ds.updateCurrency(code: 'usd');
        expect(withCurrency.currency, 'USD');
        expect(withCurrency.firstName, 'Zoë');

        final fetched = await ds.fetchProfileData();
        expect(fetched.firstName, 'Zoë');
        expect(fetched.currency, 'USD');
        expect(fetched.updatedAt, isNotNull);

        await expectLater(
          ds.updateCurrency(code: 'DOLLARS'),
          throwsA(
            isA<ServerException>().having(
              (e) => e.message,
              'message',
              ErrorMessages.invalidValues,
            ),
          ),
        );
      } finally {
        await ds.updateProfile(
          firstName: original.firstName ?? '',
          lastName: original.lastName ?? '',
        );
        await ds.updateCurrency(code: original.currency!);
      }

      final restored = await ds.fetchProfileData();
      expect(restored.firstName, original.firstName);
      expect(restored.lastName, original.lastName);
      expect(restored.currency, original.currency);
    });

    test('upload avatar sets avatar_path and is publicly served; '
        'removeAvatar clears it', () async {
      final uid = client.auth.currentUser!.id;
      try {
        final uploaded = await ds.uploadAvatar(
          bytes: _png,
          contentType: 'image/png',
        );
        expect(uploaded.avatarPath, '$uid/avatar.png');

        final url = ds.avatarPublicUrl(
          uploaded.avatarPath!,
          version: uploaded.updatedAt!.millisecondsSinceEpoch,
        );
        final response = await http.get(Uri.parse(url));
        expect(response.statusCode, 200);
        expect(response.bodyBytes, _png);

        final removed = await ds.removeAvatar();
        expect(removed.avatarPath, isNull);
        expect(await client.storage.from('avatars').list(path: uid), isEmpty);

        final gone = await http.get(
          Uri.parse(ds.avatarPublicUrl('$uid/avatar.png')),
        );
        expect(gone.statusCode, isNot(200));
      } finally {
        await ds.removeAvatar();
      }
    });

    test('rejects unsupported image types', () async {
      await expectLater(
        ds.uploadAvatar(bytes: _png, contentType: 'image/gif'),
        throwsA(isA<ServerException>()),
      );
    });

    test("cannot update demo's profile", () async {
      final demo = await track(signIn('demo@wisefox.test', _password));
      final demoId = demo.auth.currentUser!.id;
      final before =
          await demo.from('profiles').select().eq('id', demoId).single();

      await expectLater(
        guardRemote(
          () =>
              client
                  .from('profiles')
                  .update({'first_name': 'Hacked'})
                  .eq('id', demoId)
                  .select()
                  .single(),
        ),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            ErrorMessages.notFound,
          ),
        ),
      );

      final after =
          await demo.from('profiles').select().eq('id', demoId).single();
      expect(after['first_name'], before['first_name']);
    });
  });

  test('deleteAccount removes the avatar first, then the auth user', () async {
    final email =
        'throwaway+${DateTime.now().microsecondsSinceEpoch}@wisefox.test';
    final client = buildLiveClient();
    clients.add(client);
    await client.auth.signUp(
      email: email,
      password: _password,
      data: {'first_name': 'Throw', 'last_name': 'Away'},
    );
    expect(client.auth.currentSession, isNotNull);

    final ds = ProfileRemoteDataSourceImpl(supabaseClient: client);

    // If an expectation fails before deleteAccount, remove the avatar and the
    // throwaway user anyway so nothing leaks into later runs. Runs before the
    // file-level tearDown that disposes the client.
    addTearDown(() async {
      if (client.auth.currentSession == null) return;
      try {
        await ds.removeAvatar();
      } catch (_) {}
      try {
        await client.rpc('delete_my_account');
      } catch (_) {}
    });

    final profile = await ds.uploadAvatar(
      bytes: _png,
      contentType: 'image/png',
    );
    final avatarUrl = ds.avatarPublicUrl(profile.avatarPath!);
    expect((await http.get(Uri.parse(avatarUrl))).statusCode, 200);

    // The RPC alone refuses while the avatar still exists.
    await expectLater(
      guardRemote(() => client.rpc('delete_my_account')),
      throwsA(isA<ServerException>()),
    );

    await ds.deleteAccount();
    expect(client.auth.currentSession, isNull);
    expect((await http.get(Uri.parse(avatarUrl))).statusCode, isNot(200));

    final again = buildLiveClient();
    clients.add(again);
    await expectLater(
      again.auth.signInWithPassword(email: email, password: _password),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          'invalid_credentials',
        ),
      ),
    );
  });
}
