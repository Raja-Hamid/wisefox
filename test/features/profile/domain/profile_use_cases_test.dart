import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';
import 'package:wisefox/features/profile/domain/usecases/delete_account_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/fetch_profile_data_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/remove_avatar_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/sign_out_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_currency_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_password_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_profile_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/upload_avatar_use_case.dart';

class MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  late MockProfileRepository repo;
  const entity = ProfileEntity(id: 'u1', currency: 'USD');
  const Either<Failure, ProfileEntity> ok = Right(entity);
  const Either<Failure, Unit> done = Right(unit);

  setUp(() => repo = MockProfileRepository());

  test('FetchProfileDataUseCase', () async {
    when(() => repo.fetchProfileData()).thenAnswer((_) async => ok);
    expect(await FetchProfileDataUseCase(repository: repo)(NoParams()), ok);
  });

  test('UpdateProfileUseCase forwards both names', () async {
    when(
      () => repo.updateProfile(firstName: 'A', lastName: 'B'),
    ).thenAnswer((_) async => ok);
    final result = await UpdateProfileUseCase(repository: repo)(
      const UpdateProfileParams(firstName: 'A', lastName: 'B'),
    );
    expect(result, ok);
  });

  test('UpdateCurrencyUseCase forwards the code', () async {
    when(() => repo.updateCurrency(code: 'USD')).thenAnswer((_) async => ok);
    final result = await UpdateCurrencyUseCase(repository: repo)(
      const UpdateCurrencyParams(code: 'USD'),
    );
    expect(result, ok);
  });

  test('UploadAvatarUseCase forwards bytes and content type', () async {
    final bytes = Uint8List.fromList([1]);
    when(
      () => repo.uploadAvatar(bytes: bytes, contentType: 'image/png'),
    ).thenAnswer((_) async => ok);
    final result = await UploadAvatarUseCase(repository: repo)(
      UploadAvatarParams(bytes: bytes, contentType: 'image/png'),
    );
    expect(result, ok);
  });

  test('RemoveAvatarUseCase', () async {
    when(() => repo.removeAvatar()).thenAnswer((_) async => ok);
    expect(await RemoveAvatarUseCase(repository: repo)(NoParams()), ok);
  });

  test('UpdatePasswordUseCase does not trim', () async {
    when(
      () => repo.updatePassword(password: ' secret12 '),
    ).thenAnswer((_) async => done);
    final result = await UpdatePasswordUseCase(repository: repo)(
      const UpdatePasswordParams(password: ' secret12 '),
    );
    expect(result, done);
  });

  test('DeleteAccountUseCase', () async {
    when(() => repo.deleteAccount()).thenAnswer((_) async => done);
    expect(await DeleteAccountUseCase(repository: repo)(NoParams()), done);
  });

  test('SignOutUseCase', () async {
    when(() => repo.signOut()).thenAnswer((_) async => done);
    expect(await SignOutUseCase(repository: repo)(NoParams()), done);
  });
}
