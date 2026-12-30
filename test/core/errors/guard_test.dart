import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/guard.dart';

/// Runs [error] through guardRemote and returns the resulting message.
Future<String> messageFor(Object error) async {
  try {
    await guardRemote<void>(() async => throw error);
  } on ServerException catch (e) {
    return e.message;
  }
  fail('guardRemote did not throw');
}

void main() {
  test('returns the body result when nothing throws', () async {
    expect(await guardRemote(() async => 42), 42);
  });

  test('rethrows ServerException unchanged', () async {
    const original = ServerException(message: 'Already friendly');
    await expectLater(
      guardRemote<void>(() async => throw original),
      throwsA(same(original)),
    );
  });

  test('ServerException.toString returns the message', () {
    expect(const ServerException(message: 'Boom').toString(), 'Boom');
  });

  group('AuthException', () {
    final cases = <String, String>{
      'invalid_credentials': ErrorMessages.invalidCredentials,
      'email_not_confirmed': ErrorMessages.emailNotConfirmed,
      'user_already_exists': ErrorMessages.userAlreadyExists,
      'email_exists': ErrorMessages.userAlreadyExists,
      'weak_password': ErrorMessages.weakPassword,
      'over_email_send_rate_limit': ErrorMessages.emailRateLimit,
      'otp_expired': ErrorMessages.otpExpired,
      'same_password': ErrorMessages.samePassword,
    };
    cases.forEach((code, message) {
      test('code $code', () async {
        expect(
          await messageFor(
            AuthApiException('raw', statusCode: '400', code: code),
          ),
          message,
        );
        expect(await messageFor(AuthException('raw', code: code)), message);
      });
    });

    test('unknown code falls back to e.message', () async {
      expect(
        await messageFor(const AuthException('Signups not allowed', code: 'x')),
        'Signups not allowed',
      );
    });

    test('no code falls back to e.message', () async {
      expect(
        await messageFor(AuthSessionMissingException()),
        'Auth session missing!',
      );
    });

    test('empty message falls back to generic', () async {
      expect(await messageFor(const AuthException('')), ErrorMessages.generic);
    });

    test('retryable fetch (network) is a network error', () async {
      expect(
        await messageFor(AuthRetryableFetchException()),
        ErrorMessages.network,
      );
    });
  });

  group('PostgrestException', () {
    Future<String> pg(String? code, [String message = 'raw db message']) =>
        messageFor(PostgrestException(message: message, code: code));

    test('23514 check violation', () async {
      expect(await pg('23514'), ErrorMessages.invalidValues);
    });
    test('42501 permission denied', () async {
      expect(await pg('42501'), ErrorMessages.permissionDenied);
    });
    test('PGRST116 not found', () async {
      expect(await pg('PGRST116'), ErrorMessages.notFound);
    });
    for (final code in ['22023', 'P0002', '55000']) {
      test('$code from our RPCs passes the message through', () async {
        expect(
          await pg(code, 'Saving goal not found'),
          'Saving goal not found',
        );
      });
    }
    test('unknown code is generic', () async {
      expect(await pg('23505'), ErrorMessages.generic);
      expect(await pg(null), ErrorMessages.generic);
    });
  });

  group('JWT issued at future (PGRST303)', () {
    const skew = PostgrestException(
      message: 'JWT issued at future',
      code: jwtIssuedAtFutureCode,
    );
    late Duration savedDelay;

    setUp(() {
      savedDelay = jwtSkewRetryDelay;
      jwtSkewRetryDelay = Duration.zero;
    });
    tearDown(() => jwtSkewRetryDelay = savedDelay);

    test('retries and returns the result once the token is accepted', () async {
      var calls = 0;
      final result = await guardRemote(() async {
        calls++;
        if (calls < 3) throw skew;
        return 'ok';
      });
      expect(result, 'ok');
      expect(calls, 3);
    });

    test('gives up after two retries with the generic message', () async {
      var calls = 0;
      await expectLater(
        guardRemote<void>(() async {
          calls++;
          throw skew;
        }),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            ErrorMessages.generic,
          ),
        ),
      );
      expect(calls, 3);
    });

    test('other Postgrest errors are not retried', () async {
      var calls = 0;
      await expectLater(
        guardRemote<void>(() async {
          calls++;
          throw const PostgrestException(message: 'x', code: '42501');
        }),
        throwsA(isA<ServerException>()),
      );
      expect(calls, 1);
    });
  });

  group('StorageException', () {
    test('404 is not found', () async {
      expect(
        await messageFor(const StorageException('x', statusCode: '404')),
        ErrorMessages.notFound,
      );
    });
    test('not_found error is not found', () async {
      expect(
        await messageFor(
          const StorageException('x', statusCode: '400', error: 'not_found'),
        ),
        ErrorMessages.notFound,
      );
    });
    test('403 is permission denied', () async {
      expect(
        await messageFor(const StorageException('x', statusCode: '403')),
        ErrorMessages.permissionDenied,
      );
    });
    test('413 is too large', () async {
      expect(
        await messageFor(const StorageException('x', statusCode: '413')),
        ErrorMessages.fileTooLarge,
      );
    });
    test('other passes the message through', () async {
      expect(
        await messageFor(
          const StorageException('Bucket not found', statusCode: '500'),
        ),
        'Bucket not found',
      );
    });
  });

  group('network', () {
    test('SocketException', () async {
      expect(
        await messageFor(const SocketException('Connection refused')),
        ErrorMessages.network,
      );
    });
    test('ClientException', () async {
      expect(
        await messageFor(http.ClientException('Failed host lookup')),
        ErrorMessages.network,
      );
    });
    test('TimeoutException', () async {
      expect(await messageFor(TimeoutException('slow')), ErrorMessages.network);
    });
    test('network message wording', () {
      expect(
        ErrorMessages.network,
        "Can't reach the server. Check your connection.",
      );
    });
  });

  group('unexpected data', () {
    test('FormatException', () async {
      expect(
        await messageFor(const FormatException('bad')),
        ErrorMessages.unexpectedData,
      );
    });
    test('TypeError from a bad cast', () async {
      final message = await () async {
        try {
          await guardRemote<int>(
            () async => ('not a number' as dynamic) as int,
          );
        } on ServerException catch (e) {
          return e.message;
        }
        return null;
      }();
      expect(message, ErrorMessages.unexpectedData);
    });
  });

  test('anything else is generic', () async {
    expect(await messageFor(StateError('oops')), ErrorMessages.generic);
  });
}
