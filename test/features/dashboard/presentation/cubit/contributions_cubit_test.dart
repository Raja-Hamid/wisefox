import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/presentation/cubit/contributions_cubit.dart';

import '../savings_test_helpers.dart';

void main() {
  late MockFetchContributionsUseCase fetch;

  final rows = [
    SavingContributionEntity(
      id: 'c-2',
      savingId: 'g-1',
      amount: -50,
      date: DateTime(2026, 10, 2),
    ),
    SavingContributionEntity(
      id: 'c-1',
      savingId: 'g-1',
      amount: 200,
      date: DateTime(2026, 9, 1),
      note: 'Start',
    ),
  ];

  setUp(() => fetch = MockFetchContributionsUseCase());

  ContributionsCubit build() =>
      ContributionsCubit(fetchContributionsUseCase: fetch);

  test('starts empty', () {
    expect(build().state, const ContributionsState());
  });

  blocTest<ContributionsCubit, ContributionsState>(
    'load emits loading, then the list',
    setUp: () => when(() => fetch('g-1')).thenAnswer((_) async => Right(rows)),
    build: build,
    act: (c) => c.load('g-1'),
    expect:
        () => [
          const ContributionsState(status: ContributionsStatus.loading),
          ContributionsState(
            status: ContributionsStatus.ready,
            contributions: rows,
            hasData: true,
          ),
        ],
    verify: (_) => verify(() => fetch('g-1')).called(1),
  );

  blocTest<ContributionsCubit, ContributionsState>(
    'a failed first load reports the message',
    setUp:
        () => when(
          () => fetch(any()),
        ).thenAnswer((_) async => const Left(Failure('Offline'))),
    build: build,
    act: (c) => c.load('g-1'),
    expect:
        () => [
          const ContributionsState(status: ContributionsStatus.loading),
          const ContributionsState(
            status: ContributionsStatus.failure,
            error: 'Offline',
          ),
        ],
  );

  blocTest<ContributionsCubit, ContributionsState>(
    'a failed refresh keeps the list',
    setUp: () {
      var calls = 0;
      when(() => fetch(any())).thenAnswer(
        (_) async =>
            calls++ == 0 ? Right(rows) : const Left(Failure('Offline')),
      );
    },
    build: build,
    act: (c) async {
      await c.load('g-1');
      await c.refresh();
    },
    skip: 2,
    expect:
        () => [
          ContributionsState(
            status: ContributionsStatus.loading,
            contributions: rows,
            hasData: true,
          ),
          ContributionsState(
            status: ContributionsStatus.failure,
            contributions: rows,
            error: 'Offline',
            hasData: true,
          ),
        ],
  );

  blocTest<ContributionsCubit, ContributionsState>(
    'refresh before load does nothing',
    build: build,
    act: (c) => c.refresh(),
    expect: () => <ContributionsState>[],
    verify: (_) => verifyNever(() => fetch(any())),
  );

  blocTest<ContributionsCubit, ContributionsState>(
    'only the newest of overlapping loads is applied',
    setUp: () {
      var calls = 0;
      when(() => fetch(any())).thenAnswer((_) async {
        final first = calls++ == 0;
        await Future<void>.delayed(Duration(milliseconds: first ? 20 : 1));
        return Right(first ? rows : [rows.first]);
      });
    },
    build: build,
    act: (c) => Future.wait([c.load('g-1'), c.refresh()]),
    wait: const Duration(milliseconds: 40),
    expect:
        () => [
          const ContributionsState(status: ContributionsStatus.loading),
          ContributionsState(
            status: ContributionsStatus.ready,
            contributions: [rows.first],
            hasData: true,
          ),
        ],
  );
}
