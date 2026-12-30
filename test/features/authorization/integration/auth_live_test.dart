@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/authorization/data/datasources/auth_remote_data_source.dart';

import '../../../helpers/live_supabase.dart';

/// Mailpit's API on the local stack (see supabase/config.toml).
const _mailpit = 'http://127.0.0.1:55324/api/v1';

String _freshEmail() =>
    'auth-test-${DateTime.now().microsecondsSinceEpoch}-'
    '${Random().nextInt(1 << 32)}@wisefox.test';

Matcher _serverException(String message) =>
    isA<ServerException>().having((e) => e.message, 'message', message);

/// Polls Mailpit for the newest email to [recipient] and returns the 6-digit
/// code in it.
Future<String> _recoveryCodeFor(String recipient) async {
  final query = Uri.encodeQueryComponent('to:"$recipient"');
  for (var attempt = 0; attempt < 40; attempt++) {
    final list = jsonDecode(
      (await http.get(Uri.parse('$_mailpit/search?query=$query'))).body,
    );
    final messages = (list['messages'] as List?) ?? const [];
    if (messages.isNotEmpty) {
      final id = messages.first['ID'];
      final message = jsonDecode(
        (await http.get(Uri.parse('$_mailpit/message/$id'))).body,
      );
      // Match only a line that holds just the code. The body also contains
      // the recipient address, whose random suffix could be 6 digits.
      final match = RegExp(
        r'^\s*(\d{6})\s*$',
        multiLine: true,
      ).firstMatch(message['Text'] as String);
      if (match != null) return match.group(1)!;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  fail('No recovery email for $recipient in Mailpit');
}

void main() {
  const password = 'password123';
  final clients = <SupabaseClient>[];

  SupabaseClient newClient() {
    final client = buildLiveClient();
    clients.add(client);
    return client;
  }

  /// Emails created by a test; each is deleted through `delete_my_account()`.
  final created = <String, String>{};

  tearDown(() async {
    for (final MapEntry(key: email, value: pass) in created.entries) {
      final client = newClient();
      try {
        await client.auth.signInWithPassword(email: email, password: pass);
        await client.rpc('delete_my_account');
      } catch (e) {
        // ignore: avoid_print
        print('Cleanup of $email failed: $e');
      }
    }
    created.clear();
    for (final client in clients) {
      await client.dispose();
    }
    clients.clear();
  });

  Future<(AuthRemoteDataSource, String)> signUpFresh() async {
    final email = _freshEmail();
    final client = newClient();
    final dataSource = AuthRemoteDataSourceImpl(supabaseClient: client);
    final result = await dataSource.signUp(
      firstName: 'Test',
      lastName: 'Fox',
      email: email,
      password: password,
    );
    created[email] = password;
    expect(result.userId, isNotEmpty);
    return (dataSource, email);
  }

  test('sign-up opens a session and creates a profile row', () async {
    final email = _freshEmail();
    final client = newClient();
    final dataSource = AuthRemoteDataSourceImpl(supabaseClient: client);

    final result = await dataSource.signUp(
      firstName: 'Test',
      lastName: 'Fox',
      email: email,
      password: password,
    );
    created[email] = password;

    expect(result.needsEmailConfirmation, isFalse);
    expect(dataSource.currentUserId, result.userId);
    final profile =
        await client
            .from('profiles')
            .select('id, email, first_name, last_name')
            .eq('id', result.userId)
            .single();
    expect(profile, {
      'id': result.userId,
      'email': email,
      'first_name': 'Test',
      'last_name': 'Fox',
    });
  });

  test('a duplicate sign-up is reported as an existing account', () async {
    final (_, email) = await signUpFresh();

    final again = AuthRemoteDataSourceImpl(supabaseClient: newClient());
    await expectLater(
      again.signUp(
        firstName: 'Other',
        lastName: 'Fox',
        email: email,
        password: 'different-pass',
      ),
      throwsA(_serverException(ErrorMessages.userAlreadyExists)),
    );
  });

  test('sign-in with a wrong password gives a friendly message', () async {
    final dataSource = AuthRemoteDataSourceImpl(supabaseClient: newClient());

    await expectLater(
      dataSource.signIn(email: 'demo@wisefox.test', password: 'wrong-pass'),
      throwsA(_serverException(ErrorMessages.invalidCredentials)),
    );
  });

  test('sign-in returns the user with names from metadata', () async {
    final (_, email) = await signUpFresh();
    final dataSource = AuthRemoteDataSourceImpl(supabaseClient: newClient());

    final user = await dataSource.signIn(email: email, password: password);

    expect(user.email, email);
    expect(user.fullName, 'Test Fox');
  });

  test(
    'password reset by emailed code, then sign in with the new one',
    () async {
      final (_, email) = await signUpFresh();
      const newPassword = 'new-password-456';
      final client = newClient();
      final dataSource = AuthRemoteDataSourceImpl(supabaseClient: client);

      await dataSource.requestPasswordReset(email: email);
      final code = await _recoveryCodeFor(email);
      expect(code, matches(RegExp(r'^\d{6}$')));

      await expectLater(
        dataSource.verifyRecoveryOtp(
          email: email,
          token: code == '000000' ? '111111' : '000000',
        ),
        throwsA(_serverException(ErrorMessages.otpExpired)),
      );

      await dataSource.verifyRecoveryOtp(email: email, token: code);
      expect(dataSource.currentUserId, isNotNull);
      await dataSource.updatePassword(newPassword: newPassword);
      created[email] = newPassword;

      final fresh = AuthRemoteDataSourceImpl(supabaseClient: newClient());
      await expectLater(
        fresh.signIn(email: email, password: password),
        throwsA(_serverException(ErrorMessages.invalidCredentials)),
      );
      expect(
        (await fresh.signIn(email: email, password: newPassword)).email,
        email,
      );
    },
  );

  test('reauthenticate accepts the current password only', () async {
    final (dataSource, email) = await signUpFresh();

    await dataSource.reauthenticate(email: email, currentPassword: password);
    await expectLater(
      dataSource.reauthenticate(email: email, currentPassword: 'wrong-pass'),
      throwsA(_serverException(ErrorMessages.invalidCredentials)),
    );
  });
}
