import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/authorization/data/datasources/auth_remote_data_source.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

User _user({List<UserIdentity>? identities, Map<String, dynamic>? meta}) =>
    User(
      id: 'uid-1',
      appMetadata: const {},
      userMetadata: meta,
      aud: 'authenticated',
      email: 'new@wisefox.test',
      createdAt: '2026-01-01T00:00:00Z',
      identities: identities,
    );

const _identity = UserIdentity(
  id: 'uid-1',
  userId: 'uid-1',
  identityData: {},
  identityId: 'identity-1',
  provider: 'email',
  createdAt: null,
  lastSignInAt: null,
);

Session _session(User user) =>
    Session(accessToken: 'token', tokenType: 'bearer', user: user);

Matcher _serverException(String message) =>
    isA<ServerException>().having((e) => e.message, 'message', message);

void main() {
  late _MockSupabaseClient client;
  late _MockGoTrueClient auth;
  late AuthRemoteDataSourceImpl dataSource;

  setUpAll(() {
    registerFallbackValue(UserAttributes());
    registerFallbackValue(OtpType.recovery);
  });

  setUp(() {
    client = _MockSupabaseClient();
    auth = _MockGoTrueClient();
    when(() => client.auth).thenReturn(auth);
    dataSource = AuthRemoteDataSourceImpl(supabaseClient: client);
  });

  void stubSignUp(AuthResponse response) {
    when(
      () => auth.signUp(
        email: any(named: 'email'),
        password: any(named: 'password'),
        data: any(named: 'data'),
      ),
    ).thenAnswer((_) async => response);
  }

  Future<SignUpResult> signUp({String password = 'password123'}) =>
      dataSource.signUp(
        firstName: 'New',
        lastName: 'Fox',
        email: 'new@wisefox.test',
        password: password,
      );

  group('signUp', () {
    test('passes names as metadata and the password untrimmed', () async {
      final user = _user(identities: [_identity]);
      stubSignUp(AuthResponse(session: _session(user), user: user));

      await signUp(password: '  spaced password  ');

      verify(
        () => auth.signUp(
          email: 'new@wisefox.test',
          password: '  spaced password  ',
          data: {'first_name': 'New', 'last_name': 'Fox'},
        ),
      ).called(1);
    });

    test('with a session, no email confirmation is needed', () async {
      final user = _user(identities: [_identity]);
      stubSignUp(AuthResponse(session: _session(user), user: user));

      expect(
        await signUp(),
        const SignUpResult(userId: 'uid-1', needsEmailConfirmation: false),
      );
    });

    test('without a session, email confirmation is needed', () async {
      stubSignUp(AuthResponse(user: _user(identities: [_identity])));

      expect(
        await signUp(),
        const SignUpResult(userId: 'uid-1', needsEmailConfirmation: true),
      );
    });

    test('an empty identities list is reported as a duplicate', () async {
      stubSignUp(AuthResponse(user: _user(identities: const [])));

      await expectLater(
        signUp(),
        throwsA(_serverException(ErrorMessages.userAlreadyExists)),
      );
    });

    test('user_already_exists from the server maps to a friendly message', () {
      when(
        () => auth.signUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
          data: any(named: 'data'),
        ),
      ).thenThrow(
        AuthApiException(
          'User already registered',
          statusCode: '422',
          code: 'user_already_exists',
        ),
      );

      expect(
        signUp(),
        throwsA(_serverException(ErrorMessages.userAlreadyExists)),
      );
    });

    test('a null user is a generic error, not a crash', () {
      stubSignUp(AuthResponse());

      expect(signUp(), throwsA(_serverException(ErrorMessages.generic)));
    });
  });

  group('signIn', () {
    test('returns the user as an AuthModel and does not trim', () async {
      final user = _user(meta: {'first_name': 'Demo', 'last_name': 'Fox'});
      when(
        () => auth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => AuthResponse(session: _session(user)));

      final model = await dataSource.signIn(
        email: 'new@wisefox.test',
        password: ' pw ',
      );

      expect(model.id, 'uid-1');
      expect(model.fullName, 'Demo Fox');
      verify(
        () => auth.signInWithPassword(
          email: 'new@wisefox.test',
          password: ' pw ',
        ),
      ).called(1);
    });

    test('invalid_credentials maps to a friendly message', () {
      when(
        () => auth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(
        AuthApiException(
          'Invalid login credentials',
          statusCode: '400',
          code: 'invalid_credentials',
        ),
      );

      expect(
        dataSource.signIn(email: 'a@b.co', password: 'wrong-pass'),
        throwsA(_serverException(ErrorMessages.invalidCredentials)),
      );
    });

    test('network errors map to the connection message', () {
      when(
        () => auth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(const SocketException('down'));

      expect(
        dataSource.signIn(email: 'a@b.co', password: 'password123'),
        throwsA(_serverException(ErrorMessages.network)),
      );
    });
  });

  group('password recovery', () {
    test('requestPasswordReset sends no redirect', () async {
      when(() => auth.resetPasswordForEmail(any())).thenAnswer((_) async {});

      await dataSource.requestPasswordReset(email: 'a@b.co');

      verify(() => auth.resetPasswordForEmail('a@b.co')).called(1);
    });

    test('verifyRecoveryOtp verifies a recovery token', () async {
      final user = _user();
      when(
        () => auth.verifyOTP(
          email: any(named: 'email'),
          token: any(named: 'token'),
          type: any(named: 'type'),
        ),
      ).thenAnswer((_) async => AuthResponse(session: _session(user)));

      await dataSource.verifyRecoveryOtp(email: 'a@b.co', token: '123456');

      verify(
        () => auth.verifyOTP(
          email: 'a@b.co',
          token: '123456',
          type: OtpType.recovery,
        ),
      ).called(1);
    });

    test('an expired code maps to a friendly message', () {
      when(
        () => auth.verifyOTP(
          email: any(named: 'email'),
          token: any(named: 'token'),
          type: any(named: 'type'),
        ),
      ).thenThrow(
        AuthApiException(
          'Token has expired or is invalid',
          statusCode: '403',
          code: 'otp_expired',
        ),
      );

      expect(
        dataSource.verifyRecoveryOtp(email: 'a@b.co', token: '000000'),
        throwsA(_serverException(ErrorMessages.otpExpired)),
      );
    });

    test('updatePassword sends the password untrimmed', () async {
      when(
        () => auth.updateUser(any()),
      ).thenAnswer((_) async => UserResponse.fromJson({'id': 'uid-1'}));

      await dataSource.updatePassword(newPassword: ' new password ');

      final attributes =
          verify(() => auth.updateUser(captureAny())).captured.single
              as UserAttributes;
      expect(attributes.password, ' new password ');
    });

    test('same_password maps to a friendly message', () {
      when(() => auth.updateUser(any())).thenThrow(
        AuthApiException(
          'New password should be different',
          statusCode: '422',
          code: 'same_password',
        ),
      );

      expect(
        dataSource.updatePassword(newPassword: 'password123'),
        throwsA(_serverException(ErrorMessages.samePassword)),
      );
    });
  });

  test('reauthenticate signs in with the current password', () async {
    when(
      () => auth.signInWithPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => AuthResponse(session: _session(_user())));

    await dataSource.reauthenticate(
      email: 'a@b.co',
      currentPassword: 'password123',
    );

    verify(
      () => auth.signInWithPassword(email: 'a@b.co', password: 'password123'),
    ).called(1);
  });

  test('currentUserId reads the current user', () {
    when(() => auth.currentUser).thenReturn(null);
    expect(dataSource.currentUserId, isNull);

    when(() => auth.currentUser).thenReturn(_user());
    expect(dataSource.currentUserId, 'uid-1');
  });

  test('authStateChanges maps events and drops repeats', () async {
    final controller = StreamController<AuthState>();
    when(() => auth.onAuthStateChange).thenAnswer((_) => controller.stream);
    final session = _session(_user());

    final statuses = dataSource.authStateChanges().toList();
    controller
      ..add(const AuthState(AuthChangeEvent.initialSession, null))
      ..add(AuthState(AuthChangeEvent.signedIn, session))
      ..add(AuthState(AuthChangeEvent.tokenRefreshed, session))
      ..add(AuthState(AuthChangeEvent.passwordRecovery, session))
      ..add(AuthState(AuthChangeEvent.userUpdated, session))
      ..add(const AuthState(AuthChangeEvent.signedOut, null));
    await controller.close();

    expect(await statuses, [
      AuthStatus.unauthenticated,
      AuthStatus.authenticated,
      AuthStatus.passwordRecovery,
      AuthStatus.authenticated,
      AuthStatus.unauthenticated,
    ]);
  });

  test('authStateChanges reports errors as ServerException', () async {
    final controller = StreamController<AuthState>();
    when(() => auth.onAuthStateChange).thenAnswer((_) => controller.stream);

    final errors = <Object>[];
    final done = Completer<void>();
    dataSource.authStateChanges().listen(
      (_) {},
      onError: errors.add,
      onDone: done.complete,
    );
    controller.addError(AuthRetryableFetchException());
    await controller.close();
    await done.future;

    expect(errors.single, _serverException(ErrorMessages.network));
  });
}
