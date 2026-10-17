import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';

/// Messages produced by [guardRemote], exposed so callers and tests can
/// compare against them.
abstract final class ErrorMessages {
  static const network = "Can't reach the server. Check your connection.";
  static const unexpectedData = 'Received unexpected data from the server';
  static const generic = 'Something went wrong. Please try again.';
  static const invalidValues = 'Some values are invalid';
  static const permissionDenied = "You don't have permission to do that";
  static const notFound = 'Not found';

  static const invalidCredentials = 'Incorrect email or password';
  static const emailNotConfirmed =
      'Please confirm your email before signing in';
  static const userAlreadyExists = 'An account with this email already exists';
  static const weakPassword = 'Password is too weak. Use at least 8 characters';
  static const emailRateLimit =
      'Too many emails sent. Please wait a moment and try again';
  static const otpExpired = 'The code is invalid or has expired';
  static const samePassword =
      'New password must be different from your current password';

  static const fileTooLarge = 'The file is too large';
}

/// PostgREST's "JWT issued at future" code. The local stack sometimes
/// returns it for a token issued a moment ago (its clock lags right after
/// idling); the same request succeeds a second later.
const String jwtIssuedAtFutureCode = 'PGRST303';

/// How long [guardRemote] waits before retrying a [jwtIssuedAtFutureCode]
/// rejection. Tests set it to [Duration.zero].
@visibleForTesting
Duration jwtSkewRetryDelay = const Duration(seconds: 1);

/// How many times [guardRemote] retries a [jwtIssuedAtFutureCode] rejection.
const int _jwtSkewRetries = 2;

/// Runs [body] and converts any error it throws into a [ServerException]
/// carrying a user-facing message. A [ServerException] thrown by [body] is
/// rethrown unchanged.
///
/// A [PostgrestException] with [jwtIssuedAtFutureCode] is retried (up to
/// twice, [jwtSkewRetryDelay] apart) before it is reported. PostgREST
/// rejects such a request before running any SQL, so the retry is safe for
/// writes too.
///
/// Use it around every Supabase call in a datasource:
/// `Future<T> foo() => guardRemote(() async { ... });`
Future<T> guardRemote<T>(Future<T> Function() body) async {
  for (var attempt = 0; ; attempt++) {
    try {
      return await body();
    } on ServerException {
      rethrow;
    } on PostgrestException catch (e) {
      if (e.code == jwtIssuedAtFutureCode && attempt < _jwtSkewRetries) {
        await Future<void>.delayed(jwtSkewRetryDelay);
        continue;
      }
      throw ServerException(message: friendlyErrorMessage(e));
    } catch (e) {
      throw ServerException(message: friendlyErrorMessage(e));
    }
  }
}

/// Maps an arbitrary error to a user-facing message. Exposed for callers that
/// handle errors outside [guardRemote] (e.g. stream listeners).
String friendlyErrorMessage(Object error) {
  if (error is ServerException) return error.message;
  if (error is AuthException) return _authMessage(error);
  if (error is PostgrestException) return _postgrestMessage(error);
  if (error is StorageException) return _storageMessage(error);
  if (error is SocketException ||
      error is http.ClientException ||
      error is TimeoutException ||
      error is HandshakeException) {
    return ErrorMessages.network;
  }
  if (error is FormatException || error is TypeError) {
    return ErrorMessages.unexpectedData;
  }
  return ErrorMessages.generic;
}

String _authMessage(AuthException e) {
  // Network failures inside gotrue surface as AuthRetryableFetchException.
  if (e is AuthRetryableFetchException) return ErrorMessages.network;
  switch (e.code) {
    case 'invalid_credentials':
      return ErrorMessages.invalidCredentials;
    case 'email_not_confirmed':
      return ErrorMessages.emailNotConfirmed;
    case 'user_already_exists':
    case 'email_exists':
      return ErrorMessages.userAlreadyExists;
    case 'weak_password':
      return ErrorMessages.weakPassword;
    case 'over_email_send_rate_limit':
      return ErrorMessages.emailRateLimit;
    case 'otp_expired':
      return ErrorMessages.otpExpired;
    case 'same_password':
      return ErrorMessages.samePassword;
  }
  return e.message.trim().isEmpty ? ErrorMessages.generic : e.message;
}

String _postgrestMessage(PostgrestException e) {
  switch (e.code) {
    case '23514':
      return ErrorMessages.invalidValues;
    case '42501':
      return ErrorMessages.permissionDenied;
    case 'PGRST116':
      return ErrorMessages.notFound;
    // Raised by our own RPCs/triggers with human-readable messages.
    case '22023':
    case 'P0002':
    case '55000':
      return e.message.trim().isEmpty ? ErrorMessages.generic : e.message;
  }
  return ErrorMessages.generic;
}

String _storageMessage(StorageException e) {
  final status = e.statusCode;
  if (status == '404' || e.error == 'not_found') return ErrorMessages.notFound;
  if (status == '401' || status == '403') {
    return ErrorMessages.permissionDenied;
  }
  if (status == '413') return ErrorMessages.fileTooLarge;
  return e.message.trim().isEmpty ? ErrorMessages.generic : e.message;
}
