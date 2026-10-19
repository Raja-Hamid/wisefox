import 'dart:async';
import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/reauthenticate_use_case.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/domain/usecases/delete_account_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/fetch_profile_data_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/remove_avatar_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/sign_out_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_currency_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_password_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_profile_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/upload_avatar_use_case.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';

class MockFetch extends Mock implements FetchProfileDataUseCase {}

class MockUpdateProfile extends Mock implements UpdateProfileUseCase {}

class MockUpdatePassword extends Mock implements UpdatePasswordUseCase {}

class MockReauthenticate extends Mock implements ReauthenticateUseCase {}

class MockUploadAvatar extends Mock implements UploadAvatarUseCase {}

class MockRemoveAvatar extends Mock implements RemoveAvatarUseCase {}

class MockUpdateCurrency extends Mock implements UpdateCurrencyUseCase {}

class MockDeleteAccount extends Mock implements DeleteAccountUseCase {}

class MockSignOut extends Mock implements SignOutUseCase {}

class _FakeUpdateProfileParams extends Fake implements UpdateProfileParams {}

class _FakeUpdatePasswordParams extends Fake implements UpdatePasswordParams {}

class _FakeReauthParams extends Fake implements ReauthenticateParams {}

class _FakeUploadParams extends Fake implements UploadAvatarParams {}

class _FakeCurrencyParams extends Fake implements UpdateCurrencyParams {}

void main() {
  late MockFetch fetch;
  late MockUpdateProfile updateProfile;
  late MockUpdatePassword updatePassword;
  late MockReauthenticate reauthenticate;
  late MockUploadAvatar uploadAvatar;
  late MockRemoveAvatar removeAvatar;
  late MockUpdateCurrency updateCurrency;
  late MockDeleteAccount deleteAccount;
  late MockSignOut signOut;

  const profile = ProfileEntity(
    id: 'u1',
    email: 'a@b.com',
    firstName: 'Ada',
    lastName: 'Lovelace',
    currency: 'USD',
  );
  const ready = ProfileState(status: ProfileStatus.ready, profile: profile);

  setUpAll(() {
    registerFallbackValue(NoParams());
    registerFallbackValue(_FakeUpdateProfileParams());
    registerFallbackValue(_FakeUpdatePasswordParams());
    registerFallbackValue(_FakeReauthParams());
    registerFallbackValue(_FakeUploadParams());
    registerFallbackValue(_FakeCurrencyParams());
  });

  setUp(() {
    fetch = MockFetch();
    updateProfile = MockUpdateProfile();
    updatePassword = MockUpdatePassword();
    reauthenticate = MockReauthenticate();
    uploadAvatar = MockUploadAvatar();
    removeAvatar = MockRemoveAvatar();
    updateCurrency = MockUpdateCurrency();
    deleteAccount = MockDeleteAccount();
    signOut = MockSignOut();
  });

  ProfileBloc build() => ProfileBloc(
    fetchProfileDataUseCase: fetch,
    updateProfileUseCase: updateProfile,
    updatePasswordUseCase: updatePassword,
    reauthenticateUseCase: reauthenticate,
    uploadAvatarUseCase: uploadAvatar,
    removeAvatarUseCase: removeAvatar,
    updateCurrencyUseCase: updateCurrency,
    deleteAccountUseCase: deleteAccount,
    signOutUseCase: signOut,
  );

  /// Every action message the bloc emitted.
  Iterable<String> messages(List<ProfileState> states) =>
      states
          .map((s) => [s.action?.message, s.loadError])
          .expand((m) => m)
          .whereType<String>();

  group('fetch', () {
    blocTest<ProfileBloc, ProfileState>(
      'Started loads the profile',
      setUp:
          () => when(
            () => fetch(any()),
          ).thenAnswer((_) async => const Right(profile)),
      build: build,
      act: (bloc) => bloc.add(const ProfileStarted()),
      expect: () => [const ProfileState(status: ProfileStatus.loading), ready],
    );

    blocTest<ProfileBloc, ProfileState>(
      'a second fetch while loading is dropped',
      setUp: () {
        final completer = Completer<Either<Failure, ProfileEntity>>();
        when(() => fetch(any())).thenAnswer((_) => completer.future);
        Future.delayed(
          const Duration(milliseconds: 20),
          () => completer.complete(const Right(profile)),
        );
      },
      build: build,
      act: (bloc) {
        bloc.add(const ProfileStarted());
        bloc.add(const ProfileRefreshed());
      },
      wait: const Duration(milliseconds: 50),
      expect: () => [const ProfileState(status: ProfileStatus.loading), ready],
      verify: (_) => verify(() => fetch(any())).called(1),
    );

    blocTest<ProfileBloc, ProfileState>(
      'first-load failure reports loadError without "Instance of"',
      setUp:
          () => when(
            () => fetch(any()),
          ).thenAnswer((_) async => const Left(Failure('Network down'))),
      build: build,
      act: (bloc) => bloc.add(const ProfileStarted()),
      expect:
          () => [
            const ProfileState(status: ProfileStatus.loading),
            const ProfileState(
              status: ProfileStatus.failure,
              loadError: 'Network down',
            ),
          ],
    );

    blocTest<ProfileBloc, ProfileState>(
      'refresh failure keeps the profile and stays ready',
      setUp:
          () => when(
            () => fetch(any()),
          ).thenAnswer((_) async => const Left(Failure('Network down'))),
      build: build,
      seed: () => ready,
      act: (bloc) => bloc.add(const ProfileRefreshed()),
      expect: () => [ready.copyWith(loadError: 'Network down')],
    );
  });

  group('ProfileUpdated', () {
    blocTest<ProfileBloc, ProfileState>(
      'two consecutive edits both succeed with unique action ids',
      setUp: () {
        when(() => updateProfile(any())).thenAnswer((invocation) async {
          final p = invocation.positionalArguments.first as UpdateProfileParams;
          return Right(
            profile.copyWith(firstName: p.firstName, lastName: p.lastName),
          );
        });
      },
      build: build,
      seed: () => ready,
      act: (bloc) {
        bloc.add(
          const ProfileUpdated(firstName: ' Grace ', lastName: 'Hopper'),
        );
        bloc.add(const ProfileUpdated(firstName: 'Alan', lastName: 'Turing'));
      },
      verify: (bloc) {
        expect(bloc.state.profile?.fullName, 'Alan Turing');
        expect(bloc.state.action?.isSuccess, isTrue);
        verify(() => updateProfile(any())).called(2);
      },
      expect:
          () => [
            isA<ProfileState>()
                .having((s) => s.action?.id, 'id', 1)
                .having((s) => s.isBusy, 'busy', true),
            isA<ProfileState>()
                .having((s) => s.action?.id, 'id', 2)
                .having((s) => s.action?.isSuccess, 'success', true)
                .having(
                  (s) => s.action?.operation,
                  'operation',
                  ProfileOperation.updateProfile,
                )
                .having((s) => s.profile?.fullName, 'name', 'Grace Hopper'),
            isA<ProfileState>()
                .having((s) => s.action?.id, 'id', 3)
                .having((s) => s.isBusy, 'busy', true),
            isA<ProfileState>()
                .having((s) => s.action?.id, 'id', 4)
                .having((s) => s.action?.isSuccess, 'success', true)
                .having((s) => s.profile?.fullName, 'name', 'Alan Turing'),
          ],
    );

    blocTest<ProfileBloc, ProfileState>(
      'failure keeps the profile and reports a readable message',
      setUp:
          () => when(
            () => updateProfile(any()),
          ).thenAnswer((_) async => const Left(Failure('Name is too long'))),
      build: build,
      seed: () => ready,
      act:
          (bloc) =>
              bloc.add(const ProfileUpdated(firstName: 'X', lastName: 'Y')),
      expect:
          () => [
            isA<ProfileState>().having((s) => s.isBusy, 'busy', true),
            isA<ProfileState>()
                .having((s) => s.profile, 'profile', profile)
                .having((s) => s.status, 'status', ProfileStatus.ready)
                .having((s) => s.action?.isFailure, 'failure', true)
                .having(
                  (s) => s.action?.message,
                  'message',
                  'Name is too long',
                ),
          ],
    );

    blocTest<ProfileBloc, ProfileState>(
      'a raw "Instance of" failure message is replaced',
      setUp:
          () => when(() => updateProfile(any())).thenAnswer(
            (_) async =>
                const Left(Failure("Instance of 'PostgrestException'")),
          ),
      build: build,
      seed: () => ready,
      act:
          (bloc) =>
              bloc.add(const ProfileUpdated(firstName: 'X', lastName: 'Y')),
      verify: (bloc) {
        expect(bloc.state.action?.message, const Failure().message);
      },
    );
  });

  group('password', () {
    blocTest<ProfileBloc, ProfileState>(
      'without a current password only updates',
      setUp:
          () => when(
            () => updatePassword(any()),
          ).thenAnswer((_) async => const Right(unit)),
      build: build,
      seed: () => ready,
      act:
          (bloc) =>
              bloc.add(const PasswordChangeRequested(newPassword: 'n3wPass!')),
      verify: (bloc) {
        expect(bloc.state.action?.isSuccess, isTrue);
        expect(bloc.state.action?.operation, ProfileOperation.changePassword);
        expect(bloc.state.profile, profile);
        verifyNever(() => reauthenticate(any()));
      },
    );

    blocTest<ProfileBloc, ProfileState>(
      'a wrong current password fails before updating',
      setUp:
          () => when(() => reauthenticate(any())).thenAnswer(
            (_) async => const Left(Failure('Current password is incorrect.')),
          ),
      build: build,
      seed: () => ready,
      act:
          (bloc) => bloc.add(
            const PasswordChangeRequested(
              currentPassword: 'old',
              newPassword: 'n3wPass!',
            ),
          ),
      verify: (bloc) {
        expect(bloc.state.action?.isFailure, isTrue);
        expect(bloc.state.action?.message, 'Current password is incorrect.');
        verifyNever(() => updatePassword(any()));
      },
    );

    blocTest<ProfileBloc, ProfileState>(
      'a correct current password reauthenticates with the profile email',
      setUp: () {
        when(
          () => reauthenticate(any()),
        ).thenAnswer((_) async => const Right(unit));
        when(
          () => updatePassword(any()),
        ).thenAnswer((_) async => const Right(unit));
      },
      build: build,
      seed: () => ready,
      act:
          (bloc) => bloc.add(
            const PasswordChangeRequested(
              currentPassword: 'old',
              newPassword: 'n3wPass!',
            ),
          ),
      verify: (bloc) {
        expect(bloc.state.action?.isSuccess, isTrue);
        final params =
            verify(() => reauthenticate(captureAny())).captured.single
                as ReauthenticateParams;
        expect(params.email, 'a@b.com');
        expect(params.currentPassword, 'old');
      },
    );
  });

  group('avatar and currency', () {
    final withAvatar = profile.copyWith(avatarPath: 'u1/avatar.jpg');

    blocTest<ProfileBloc, ProfileState>(
      'AvatarChanged replaces the profile with the server row',
      setUp:
          () => when(
            () => uploadAvatar(any()),
          ).thenAnswer((_) async => Right(withAvatar)),
      build: build,
      seed: () => ready,
      act:
          (bloc) => bloc.add(
            AvatarChanged(
              bytes: Uint8List.fromList([1, 2, 3]),
              contentType: 'image/jpeg',
            ),
          ),
      verify: (bloc) {
        expect(bloc.state.profile, withAvatar);
        expect(bloc.state.action?.operation, ProfileOperation.changeAvatar);
        expect(bloc.state.action?.isSuccess, isTrue);
        final params =
            verify(() => uploadAvatar(captureAny())).captured.single
                as UploadAvatarParams;
        expect(params.contentType, 'image/jpeg');
      },
    );

    blocTest<ProfileBloc, ProfileState>(
      'AvatarChanged failure keeps the old profile',
      setUp:
          () => when(
            () => uploadAvatar(any()),
          ).thenAnswer((_) async => const Left(Failure('Image too large'))),
      build: build,
      seed: () => ready,
      act:
          (bloc) => bloc.add(
            AvatarChanged(bytes: Uint8List(1), contentType: 'image/png'),
          ),
      verify: (bloc) {
        expect(bloc.state.profile, profile);
        expect(bloc.state.action?.isFailure, isTrue);
        expect(bloc.state.action?.message, 'Image too large');
      },
    );

    blocTest<ProfileBloc, ProfileState>(
      'AvatarRemoved replaces the profile with the server row',
      setUp:
          () => when(
            () => removeAvatar(any()),
          ).thenAnswer((_) async => const Right(profile)),
      build: build,
      seed:
          () => ProfileState(status: ProfileStatus.ready, profile: withAvatar),
      act: (bloc) => bloc.add(const AvatarRemoved()),
      verify: (bloc) {
        expect(bloc.state.profile?.avatarPath, isNull);
        expect(bloc.state.action?.operation, ProfileOperation.removeAvatar);
      },
    );

    blocTest<ProfileBloc, ProfileState>(
      'CurrencyChanged replaces the profile with the server row',
      setUp:
          () => when(
            () => updateCurrency(any()),
          ).thenAnswer((_) async => Right(profile.copyWith(currency: 'EUR'))),
      build: build,
      seed: () => ready,
      act: (bloc) => bloc.add(const CurrencyChanged('EUR')),
      verify: (bloc) {
        expect(bloc.state.profile?.currency, 'EUR');
        expect(bloc.state.action?.operation, ProfileOperation.changeCurrency);
        final params =
            verify(() => updateCurrency(captureAny())).captured.single
                as UpdateCurrencyParams;
        expect(params.code, 'EUR');
      },
    );
  });

  group('session ending', () {
    blocTest<ProfileBloc, ProfileState>(
      'AccountDeletionRequested clears the profile on success',
      setUp:
          () => when(
            () => deleteAccount(any()),
          ).thenAnswer((_) async => const Right(unit)),
      build: build,
      seed: () => ready,
      act: (bloc) => bloc.add(const AccountDeletionRequested()),
      expect:
          () => [
            isA<ProfileState>()
                .having((s) => s.isBusy, 'busy', true)
                .having(
                  (s) => s.action?.operation,
                  'operation',
                  ProfileOperation.deleteAccount,
                ),
            isA<ProfileState>()
                .having((s) => s.profile, 'profile', isNull)
                .having((s) => s.status, 'status', ProfileStatus.initial)
                .having((s) => s.action?.isSuccess, 'success', true)
                .having(
                  (s) => s.action?.operation,
                  'operation',
                  ProfileOperation.deleteAccount,
                ),
          ],
    );

    blocTest<ProfileBloc, ProfileState>(
      'AccountDeletionRequested failure keeps the profile when the reload '
      'fails too',
      setUp: () {
        when(
          () => deleteAccount(any()),
        ).thenAnswer((_) async => const Left(Failure('Could not delete')));
        when(
          () => fetch(any()),
        ).thenAnswer((_) async => const Left(Failure('offline')));
      },
      build: build,
      seed: () => ready,
      act: (bloc) => bloc.add(const AccountDeletionRequested()),
      verify: (bloc) {
        expect(bloc.state.profile, profile);
        expect(bloc.state.action?.isFailure, isTrue);
        expect(bloc.state.action?.message, 'Could not delete');
      },
    );

    blocTest<ProfileBloc, ProfileState>(
      'AccountDeletionRequested failure reloads the profile, so a photo the '
      'attempt already removed is gone from the state',
      setUp: () {
        when(
          () => deleteAccount(any()),
        ).thenAnswer((_) async => const Left(Failure('Could not delete')));
        when(() => fetch(any())).thenAnswer((_) async => const Right(profile));
      },
      build: build,
      seed:
          () => ready.copyWith(
            profile: profile.copyWith(avatarPath: 'u1/avatar-1.jpg'),
          ),
      act: (bloc) => bloc.add(const AccountDeletionRequested()),
      expect:
          () => [
            isA<ProfileState>().having((s) => s.isBusy, 'busy', true),
            isA<ProfileState>()
                .having((s) => s.profile, 'profile', profile)
                .having((s) => s.profile?.avatarPath, 'avatarPath', isNull)
                .having((s) => s.action?.isFailure, 'failure', true)
                .having(
                  (s) => s.action?.message,
                  'message',
                  'Could not delete',
                ),
          ],
      verify: (_) => verify(() => fetch(any())).called(1),
    );

    blocTest<ProfileBloc, ProfileState>(
      'a failed sign-out does not reload the profile',
      setUp:
          () => when(
            () => signOut(any()),
          ).thenAnswer((_) async => const Left(Failure('nope'))),
      build: build,
      seed: () => ready,
      act: (bloc) => bloc.add(const SignOutRequested()),
      verify: (bloc) {
        verifyNever(() => fetch(any()));
        expect(bloc.state.action?.isFailure, isTrue);
      },
    );

    blocTest<ProfileBloc, ProfileState>(
      'SignOutRequested clears the profile on success',
      setUp:
          () => when(
            () => signOut(any()),
          ).thenAnswer((_) async => const Right(unit)),
      build: build,
      seed: () => ready,
      act: (bloc) => bloc.add(const SignOutRequested()),
      verify: (bloc) {
        expect(bloc.state.profile, isNull);
        expect(bloc.state.action?.isSuccess, isTrue);
        expect(bloc.state.action?.operation, ProfileOperation.signOut);
      },
    );
  });

  test('no emitted message contains "Instance of"', () async {
    when(() => fetch(any())).thenAnswer((_) async => const Left(Failure('')));
    when(
      () => updateProfile(any()),
    ).thenAnswer((_) async => const Left(Failure("Instance of 'Foo'")));
    when(
      () => updateCurrency(any()),
    ).thenAnswer((_) async => const Left(Failure('Bad currency')));
    when(
      () => signOut(any()),
    ).thenAnswer((_) async => const Left(Failure("Instance of 'Bar'")));
    final bloc = build();
    final states = <ProfileState>[];
    final sub = bloc.stream.listen(states.add);
    bloc
      ..add(const ProfileStarted())
      ..add(const ProfileUpdated(firstName: 'A', lastName: 'B'))
      ..add(const CurrencyChanged('XXX'))
      ..add(const SignOutRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await sub.cancel();
    await bloc.close();
    final all = messages(states).toList();
    expect(all, isNotEmpty);
    for (final m in all) {
      expect(m, isNot(contains('Instance of')));
    }
  });

  group('ProfileState helpers', () {
    test('profileChanged fires only for a new non-null profile', () {
      expect(ProfileState.profileChanged(const ProfileState(), ready), isTrue);
      expect(ProfileState.profileChanged(ready, ready.copyWith()), isFalse);
      expect(ProfileState.profileChanged(ready, const ProfileState()), isFalse);
    });
  });
}
