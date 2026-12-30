import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';
import 'package:wisefox/features/authorization/domain/usecases/reauthenticate_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/request_password_reset_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/set_new_password_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_in_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_up_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/verify_recovery_otp_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/watch_auth_status_use_case.dart';

class _MockRepository extends Mock implements AuthRepository {}

void main() {
  late _MockRepository repository;

  setUp(() => repository = _MockRepository());

  test('SignUpUseCase forwards names, email and password', () async {
    const result = SignUpResult(userId: 'u', needsEmailConfirmation: false);
    when(
      () => repository.signUp(
        firstName: any(named: 'firstName'),
        lastName: any(named: 'lastName'),
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Right(result));

    final out = await SignUpUseCase(repository: repository)(
      SignUpParams(
        entity: const AuthEntity(
          email: 'a@b.co',
          firstName: 'A',
          lastName: 'B',
        ),
        password: ' pw ',
      ),
    );

    expect(out, const Right<Failure, SignUpResult>(result));
    verify(
      () => repository.signUp(
        firstName: 'A',
        lastName: 'B',
        email: 'a@b.co',
        password: ' pw ',
      ),
    ).called(1);
  });

  test('SignInUseCase forwards email and password', () async {
    when(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Left(Failure('x')));

    await SignInUseCase(repository: repository)(
      SignInParams(entity: const AuthEntity(email: 'a@b.co'), password: 'pw'),
    );

    verify(() => repository.signIn(email: 'a@b.co', password: 'pw')).called(1);
  });

  test('recovery and password use cases forward their params', () async {
    when(
      () => repository.requestPasswordReset(email: any(named: 'email')),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => repository.verifyRecoveryOtp(
        email: any(named: 'email'),
        token: any(named: 'token'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => repository.updatePassword(newPassword: any(named: 'newPassword')),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => repository.reauthenticate(
        email: any(named: 'email'),
        currentPassword: any(named: 'currentPassword'),
      ),
    ).thenAnswer((_) async => const Right(unit));

    await RequestPasswordResetUseCase(repository: repository)(
      RequestPasswordResetParams(email: 'a@b.co'),
    );
    await VerifyRecoveryOtpUseCase(repository: repository)(
      VerifyRecoveryOtpParams(email: 'a@b.co', token: '123456'),
    );
    await SetNewPasswordUseCase(repository: repository)(
      SetNewPasswordParams(newPassword: 'newpass123'),
    );
    await ReauthenticateUseCase(repository: repository)(
      ReauthenticateParams(email: 'a@b.co', currentPassword: 'password123'),
    );

    verify(() => repository.requestPasswordReset(email: 'a@b.co')).called(1);
    verify(
      () => repository.verifyRecoveryOtp(email: 'a@b.co', token: '123456'),
    ).called(1);
    verify(
      () => repository.updatePassword(newPassword: 'newpass123'),
    ).called(1);
    verify(
      () => repository.reauthenticate(
        email: 'a@b.co',
        currentPassword: 'password123',
      ),
    ).called(1);
  });

  test('WatchAuthStatusUseCase returns the repository stream', () async {
    when(
      () => repository.watchAuthStatus(),
    ).thenAnswer((_) => Stream.value(const Right(AuthStatus.authenticated)));

    expect(
      await WatchAuthStatusUseCase(repository: repository)().toList(),
      const [Right<Failure, AuthStatus>(AuthStatus.authenticated)],
    );
  });
}
