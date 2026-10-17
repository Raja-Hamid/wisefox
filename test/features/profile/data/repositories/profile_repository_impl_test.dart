import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:wisefox/features/profile/data/models/profile_model.dart';
import 'package:wisefox/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';

class MockProfileRemoteDataSource extends Mock
    implements ProfileRemoteDataSource {}

void main() {
  late MockProfileRemoteDataSource dataSource;
  late ProfileRepositoryImpl repository;

  const model = ProfileModel(
    id: 'u1',
    email: 'a@b.test',
    firstName: 'Demo',
    lastName: 'Fox',
    currency: 'USD',
    avatarPath: 'u1/avatar.png',
  );
  final entity = model.toEntity();
  const serverError = ServerException(message: 'Not found');

  setUpAll(() => registerFallbackValue(Uint8List(0)));

  setUp(() {
    dataSource = MockProfileRemoteDataSource();
    repository = ProfileRepositoryImpl(remoteDataSource: dataSource);
  });

  /// Runs the shared success / ServerException / unknown-error checks.
  void contract<R, T>(
    String name, {
    required Future<R> Function() stub,
    required Future<Either<Failure, T>> Function() act,
    required R answer,
    required T expected,
  }) {
    group(name, () {
      test('returns Right on success', () async {
        when(stub).thenAnswer((_) async => answer);
        final result = await act();
        expect(result, Right<Failure, T>(expected));
        // Entities come back as ProfileEntity, not ProfileModel.
        result.map((value) {
          if (value is ProfileEntity) {
            expect(value.runtimeType, ProfileEntity);
          }
        });
        verify(stub).called(1);
      });

      test('maps ServerException to its message', () async {
        when(stub).thenThrow(serverError);
        expect(await act(), Left<Failure, T>(const Failure('Not found')));
      });

      test('maps any other error to the generic failure', () async {
        when(stub).thenThrow(StateError('boom'));
        expect(
          await act(),
          Left<Failure, T>(const Failure(ErrorMessages.generic)),
        );
      });
    });
  }

  contract<ProfileModel, ProfileEntity>(
    'fetchProfileData',
    stub: () => dataSource.fetchProfileData(),
    act: () => repository.fetchProfileData(),
    answer: model,
    expected: entity,
  );

  contract<ProfileModel, ProfileEntity>(
    'updateProfile',
    stub: () => dataSource.updateProfile(firstName: 'Demo', lastName: 'Fox'),
    act: () => repository.updateProfile(firstName: 'Demo', lastName: 'Fox'),
    answer: model,
    expected: entity,
  );

  contract<ProfileModel, ProfileEntity>(
    'updateCurrency',
    stub: () => dataSource.updateCurrency(code: 'USD'),
    act: () => repository.updateCurrency(code: 'USD'),
    answer: model,
    expected: entity,
  );

  final bytes = Uint8List.fromList([1, 2, 3]);
  contract<ProfileModel, ProfileEntity>(
    'uploadAvatar',
    stub: () => dataSource.uploadAvatar(bytes: bytes, contentType: 'image/png'),
    act: () => repository.uploadAvatar(bytes: bytes, contentType: 'image/png'),
    answer: model,
    expected: entity,
  );

  contract<ProfileModel, ProfileEntity>(
    'removeAvatar',
    stub: () => dataSource.removeAvatar(),
    act: () => repository.removeAvatar(),
    answer: model,
    expected: entity,
  );

  contract<void, Unit>(
    'updatePassword passes the password through untouched',
    stub: () => dataSource.updatePassword(password: ' pass word '),
    act: () => repository.updatePassword(password: ' pass word '),
    answer: null,
    expected: unit,
  );

  contract<void, Unit>(
    'deleteAccount',
    stub: () => dataSource.deleteAccount(),
    act: () => repository.deleteAccount(),
    answer: null,
    expected: unit,
  );

  contract<void, Unit>(
    'signOut',
    stub: () => dataSource.signOut(),
    act: () => repository.signOut(),
    answer: null,
    expected: unit,
  );

  test('avatarPublicUrl delegates to the datasource', () {
    when(
      () => dataSource.avatarPublicUrl('u1/avatar.png', version: 7),
    ).thenReturn('http://x/avatar.png?v=7');
    expect(
      repository.avatarPublicUrl('u1/avatar.png', version: 7),
      'http://x/avatar.png?v=7',
    );
  });
}
