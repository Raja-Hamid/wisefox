import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/domain/entities/sign_up_result.dart';
import 'package:wisefox/features/authorization/domain/usecases/request_password_reset_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/set_new_password_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_in_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_up_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/verify_recovery_otp_use_case.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';

class _MockSignUp extends Mock implements SignUpUseCase {}

class _MockSignIn extends Mock implements SignInUseCase {}

class _MockRequestReset extends Mock implements RequestPasswordResetUseCase {}

class _MockVerifyOtp extends Mock implements VerifyRecoveryOtpUseCase {}

class _MockSetPassword extends Mock implements SetNewPasswordUseCase {}

void main() {
  late _MockSignUp signUp;
  late _MockSignIn signIn;
  late _MockRequestReset requestReset;
  late _MockVerifyOtp verifyOtp;
  late _MockSetPassword setPassword;

  setUpAll(() {
    registerFallbackValue(
      SignUpParams(entity: const AuthEntity(email: ''), password: ''),
    );
    registerFallbackValue(
      SignInParams(entity: const AuthEntity(email: ''), password: ''),
    );
    registerFallbackValue(RequestPasswordResetParams(email: ''));
    registerFallbackValue(VerifyRecoveryOtpParams(email: '', token: ''));
    registerFallbackValue(SetNewPasswordParams(newPassword: ''));
  });

  setUp(() {
    signUp = _MockSignUp();
    signIn = _MockSignIn();
    requestReset = _MockRequestReset();
    verifyOtp = _MockVerifyOtp();
    setPassword = _MockSetPassword();
  });

  AuthBloc build() => AuthBloc(
    signUpUseCase: signUp,
    signInUseCase: signIn,
    requestPasswordResetUseCase: requestReset,
    verifyRecoveryOtpUseCase: verifyOtp,
    setNewPasswordUseCase: setPassword,
  );

  const user = AuthEntity(id: 'u1', email: 'a@b.co');
  final signInEvent = SignInRequested(entity: user, password: 'secret123');
  final signUpEvent = SignUpRequested(entity: user, password: 'secret123');
  const resetEvent = RecoveryCodeSubmitted(
    email: 'a@b.co',
    code: '123456',
    newPassword: 'newsecret1',
  );

  TypeMatcher<AuthState> action(
    AuthActionKind kind,
    AuthOperation op, [
    Object? message,
  ]) => isA<AuthState>()
      .having((s) => s.pending, 'pending', isNull)
      .having((s) => s.action?.kind, 'kind', kind)
      .having((s) => s.action?.operation, 'operation', op)
      .having((s) => s.action?.message, 'message', message ?? anything)
      .having(
        (s) => s.action?.message,
        'message',
        isNot(contains('Instance of')),
      );

  Matcher pending(AuthOperation op) =>
      isA<AuthState>().having((s) => s.pending, 'pending', op);

  group('failure messages', () {
    for (final raw in ["Instance of 'AuthApiException'", '', '  ']) {
      blocTest<AuthBloc, AuthState>(
        'a failure with message "$raw" shows the generic message',
        setUp:
            () => when(
              () => signIn(any()),
            ).thenAnswer((_) async => Left(Failure(raw))),
        build: build,
        act: (bloc) => bloc.add(signInEvent),
        expect:
            () => [
              pending(AuthOperation.signIn),
              action(
                AuthActionKind.failure,
                AuthOperation.signIn,
                Failure.genericMessage,
              ),
            ],
      );
    }
  });

  group('sign in', () {
    blocTest<AuthBloc, AuthState>(
      'reports success',
      setUp:
          () => when(
            () => signIn(any()),
          ).thenAnswer((_) async => const Right(user)),
      build: build,
      act: (bloc) => bloc.add(signInEvent),
      expect:
          () => [
            pending(AuthOperation.signIn),
            action(AuthActionKind.success, AuthOperation.signIn),
          ],
    );

    blocTest<AuthBloc, AuthState>(
      'reports the failure message',
      setUp:
          () => when(() => signIn(any())).thenAnswer(
            (_) async => const Left(Failure('Incorrect email or password')),
          ),
      build: build,
      act: (bloc) => bloc.add(signInEvent),
      expect:
          () => [
            pending(AuthOperation.signIn),
            action(
              AuthActionKind.failure,
              AuthOperation.signIn,
              'Incorrect email or password',
            ),
          ],
    );

    blocTest<AuthBloc, AuthState>(
      'two equal failures in a row get distinct action ids',
      setUp:
          () => when(
            () => signIn(any()),
          ).thenAnswer((_) async => const Left(Failure('Nope'))),
      build: build,
      act:
          (bloc) =>
              bloc
                ..add(signInEvent)
                ..add(signInEvent),
      verify: (bloc) => expect(bloc.state.action!.id, 2),
      expect:
          () => [
            pending(AuthOperation.signIn),
            action(AuthActionKind.failure, AuthOperation.signIn),
            pending(AuthOperation.signIn),
            action(AuthActionKind.failure, AuthOperation.signIn),
          ],
    );
  });

  group('sign up', () {
    for (final needsConfirmation in [true, false]) {
      blocTest<AuthBloc, AuthState>(
        'keeps the result (needsEmailConfirmation: $needsConfirmation)',
        setUp:
            () => when(() => signUp(any())).thenAnswer(
              (_) async => Right(
                SignUpResult(
                  userId: 'u1',
                  needsEmailConfirmation: needsConfirmation,
                ),
              ),
            ),
        build: build,
        act: (bloc) => bloc.add(signUpEvent),
        expect:
            () => [
              pending(AuthOperation.signUp),
              action(
                AuthActionKind.success,
                AuthOperation.signUp,
                needsConfirmation
                    ? contains('Check your inbox')
                    : 'Account created',
              ).having(
                (s) => s.signUpResult?.needsEmailConfirmation,
                'needsEmailConfirmation',
                needsConfirmation,
              ),
            ],
        verify:
            (bloc) => expect(bloc.state.action!.message, isNot(contains('u1'))),
      );
    }
  });

  group('password reset', () {
    blocTest<AuthBloc, AuthState>(
      'PasswordResetRequested sends the code to the trimmed email',
      setUp:
          () => when(
            () => requestReset(any()),
          ).thenAnswer((_) async => const Right(unit)),
      build: build,
      act: (bloc) => bloc.add(const PasswordResetRequested(email: ' a@b.co ')),
      expect:
          () => [
            pending(AuthOperation.requestPasswordReset),
            action(
              AuthActionKind.success,
              AuthOperation.requestPasswordReset,
              'We sent a 6-digit code to a@b.co',
            ),
          ],
      verify: (_) {
        final params =
            verify(() => requestReset(captureAny())).captured.single
                as RequestPasswordResetParams;
        expect(params.email, 'a@b.co');
      },
    );

    blocTest<AuthBloc, AuthState>(
      'verifies the code, then saves the password, reporting once',
      setUp: () {
        when(() => verifyOtp(any())).thenAnswer((_) async => const Right(unit));
        when(
          () => setPassword(any()),
        ).thenAnswer((_) async => const Right(unit));
      },
      build: build,
      act: (bloc) => bloc.add(resetEvent),
      expect:
          () => [
            pending(AuthOperation.resetPassword),
            action(AuthActionKind.success, AuthOperation.resetPassword),
          ],
      verify: (_) {
        verifyInOrder([() => verifyOtp(any()), () => setPassword(any())]);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a wrong code fails without trying to save the password',
      setUp:
          () => when(() => verifyOtp(any())).thenAnswer(
            (_) async =>
                const Left(Failure('The code is invalid or has expired')),
          ),
      build: build,
      act: (bloc) => bloc.add(resetEvent),
      expect:
          () => [
            pending(AuthOperation.resetPassword),
            action(
              AuthActionKind.failure,
              AuthOperation.resetPassword,
              'The code is invalid or has expired',
            ),
          ],
      verify: (_) => verifyNever(() => setPassword(any())),
    );

    blocTest<AuthBloc, AuthState>(
      'a failed password save reports a failure; the retry skips the used '
      'code and succeeds',
      setUp: () {
        when(() => verifyOtp(any())).thenAnswer((_) async => const Right(unit));
        var calls = 0;
        when(() => setPassword(any())).thenAnswer(
          (_) async =>
              calls++ == 0
                  ? const Left(Failure('Choose a different password'))
                  : const Right(unit),
        );
      },
      build: build,
      act:
          (bloc) =>
              bloc
                ..add(resetEvent)
                ..add(resetEvent),
      expect:
          () => [
            pending(AuthOperation.resetPassword),
            action(
              AuthActionKind.failure,
              AuthOperation.resetPassword,
              'Choose a different password',
            ),
            pending(AuthOperation.resetPassword),
            action(AuthActionKind.success, AuthOperation.resetPassword),
          ],
      verify: (_) {
        verify(() => verifyOtp(any())).called(1);
        verify(() => setPassword(any())).called(2);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'requesting a new code forgets the verified one',
      setUp: () {
        when(
          () => requestReset(any()),
        ).thenAnswer((_) async => const Right(unit));
        when(() => verifyOtp(any())).thenAnswer((_) async => const Right(unit));
        when(
          () => setPassword(any()),
        ).thenAnswer((_) async => const Left(Failure('Nope')));
      },
      build: build,
      act:
          (bloc) =>
              bloc
                ..add(resetEvent)
                ..add(const PasswordResetRequested(email: 'a@b.co'))
                ..add(resetEvent),
      skip: 6,
      verify: (_) => verify(() => verifyOtp(any())).called(2),
    );
  });
}
