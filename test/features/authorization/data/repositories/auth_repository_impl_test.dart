import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/authorization/data/datasources/auth_remote_data_source.dart';
import 'package:wisefox/features/authorization/data/models/auth_model.dart';
import 'package:wisefox/features/authorization/data/repositories/auth_repository_impl.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';

class _MockDataSource extends Mock implements AuthRemoteDataSource {}

const _error = ServerException(message: 'Boom');

void main() {
  late _MockDataSource dataSource;
  late AuthRepositoryImpl repository;

  setUp(() {
    dataSource = _MockDataSource();
    repository = AuthRepositoryImpl(remoteDataSource: dataSource);
  });

  group('signUp', () {
    Future<Either<Failure, SignUpResult>> call() => repository.signUp(
      firstName: 'A',
      lastName: 'B',
      email: 'a@b.co',
      password: 'password123',
    );

    When<Future<SignUpResult>> stub() => when(
      () => dataSource.signUp(
        firstName: any(named: 'firstName'),
        lastName: any(named: 'lastName'),
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );

    test('returns the result', () async {
      const result = SignUpResult(userId: 'u', needsEmailConfirmation: false);
      stub().thenAnswer((_) async => result);

      expect(await call(), const Right<Failure, SignUpResult>(result));
    });

    test('maps ServerException to Failure', () async {
      stub().thenThrow(_error);

      expect(await call(), const Left<Failure, SignUpResult>(Failure('Boom')));
    });

    test('maps any other error to the generic Failure', () async {
      stub().thenThrow(StateError('boom'));

      expect(
        await call(),
        const Left<Failure, SignUpResult>(Failure(ErrorMessages.generic)),
      );
    });
  });

  group('signIn', () {
    When<Future<AuthModel>> stub() => when(
      () => dataSource.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );

    test('returns an AuthEntity', () async {
      stub().thenAnswer(
        (_) async => const AuthModel(
          id: 'u',
          firstName: 'A',
          lastName: 'B',
          email: 'a@b.co',
        ),
      );

      final result = await repository.signIn(email: 'a@b.co', password: 'pw');

      expect(
        result,
        const Right<Failure, AuthEntity>(
          AuthEntity(id: 'u', firstName: 'A', lastName: 'B', email: 'a@b.co'),
        ),
      );
    });

    test('maps ServerException to Failure', () async {
      stub().thenThrow(_error);

      expect(
        await repository.signIn(email: 'a@b.co', password: 'pw'),
        const Left<Failure, AuthEntity>(Failure('Boom')),
      );
    });

    test('maps any other error to the generic Failure', () async {
      stub().thenThrow(StateError('boom'));

      expect(
        await repository.signIn(email: 'a@b.co', password: 'pw'),
        const Left<Failure, AuthEntity>(Failure(ErrorMessages.generic)),
      );
    });
  });

  group('unit-returning calls', () {
    final cases = <
      String,
      (void Function(), Future<Either<Failure, Unit>> Function())
    >{
      'requestPasswordReset': (
        () => when(
          () => dataSource.requestPasswordReset(email: any(named: 'email')),
        ).thenThrow(_error),
        () => repository.requestPasswordReset(email: 'a@b.co'),
      ),
      'verifyRecoveryOtp': (
        () => when(
          () => dataSource.verifyRecoveryOtp(
            email: any(named: 'email'),
            token: any(named: 'token'),
          ),
        ).thenThrow(_error),
        () => repository.verifyRecoveryOtp(email: 'a@b.co', token: '123456'),
      ),
      'updatePassword': (
        () => when(
          () =>
              dataSource.updatePassword(newPassword: any(named: 'newPassword')),
        ).thenThrow(_error),
        () => repository.updatePassword(newPassword: 'password123'),
      ),
      'reauthenticate': (
        () => when(
          () => dataSource.reauthenticate(
            email: any(named: 'email'),
            currentPassword: any(named: 'currentPassword'),
          ),
        ).thenThrow(_error),
        () => repository.reauthenticate(
          email: 'a@b.co',
          currentPassword: 'password123',
        ),
      ),
    };

    for (final MapEntry(key: name, value: (stubFailure, run))
        in cases.entries) {
      test('$name maps ServerException to Failure', () async {
        stubFailure();
        expect(await run(), const Left<Failure, Unit>(Failure('Boom')));
      });
    }

    test('a Unit call maps any other error to the generic Failure', () async {
      when(
        () => dataSource.updatePassword(newPassword: any(named: 'newPassword')),
      ).thenThrow(StateError('boom'));

      expect(
        await repository.updatePassword(newPassword: 'password123'),
        const Left<Failure, Unit>(Failure(ErrorMessages.generic)),
      );
    });

    test('requestPasswordReset returns unit on success', () async {
      when(
        () => dataSource.requestPasswordReset(email: any(named: 'email')),
      ).thenAnswer((_) async {});

      expect(
        await repository.requestPasswordReset(email: 'a@b.co'),
        const Right<Failure, Unit>(unit),
      );
      verify(() => dataSource.requestPasswordReset(email: 'a@b.co')).called(1);
    });

    test('verifyRecoveryOtp and updatePassword pass their arguments', () async {
      when(
        () => dataSource.verifyRecoveryOtp(
          email: any(named: 'email'),
          token: any(named: 'token'),
        ),
      ).thenAnswer((_) async {});
      when(
        () => dataSource.updatePassword(newPassword: any(named: 'newPassword')),
      ).thenAnswer((_) async {});

      expect(
        await repository.verifyRecoveryOtp(email: 'a@b.co', token: '123456'),
        const Right<Failure, Unit>(unit),
      );
      expect(
        await repository.updatePassword(newPassword: ' x '),
        const Right<Failure, Unit>(unit),
      );
      verify(
        () => dataSource.verifyRecoveryOtp(email: 'a@b.co', token: '123456'),
      ).called(1);
      verify(() => dataSource.updatePassword(newPassword: ' x ')).called(1);
    });
  });

  test('currentUserId delegates to the datasource', () {
    when(() => dataSource.currentUserId).thenReturn('u');
    expect(repository.currentUserId, 'u');
  });

  test('watchAuthStatus wraps values and turns errors into Left', () async {
    final controller = StreamController<AuthStatus>();
    when(
      () => dataSource.authStateChanges(),
    ).thenAnswer((_) => controller.stream);

    final events = repository.watchAuthStatus().toList();
    controller
      ..add(AuthStatus.authenticated)
      ..addError(_error)
      ..add(AuthStatus.unauthenticated);
    await controller.close();

    expect(await events, const [
      Right<Failure, AuthStatus>(AuthStatus.authenticated),
      Left<Failure, AuthStatus>(Failure('Boom')),
      Right<Failure, AuthStatus>(AuthStatus.unauthenticated),
    ]);
  });
}
