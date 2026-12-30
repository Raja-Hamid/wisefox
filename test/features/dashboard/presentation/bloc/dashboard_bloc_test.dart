import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/dashboard/domain/entities/dashboard_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_contribution_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_spending_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_spending_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_dashboard_data.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_spending_use_case.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';

class MockRepository extends Mock implements DashboardRepository {}

DashboardBloc buildBloc(DashboardRepository repo) => DashboardBloc(
  fetchDashboardDataUseCase: FetchDashboardDataUseCase(repository: repo),
  addIncomeUseCase: AddIncomeUseCase(repository: repo),
  updateIncomeUseCase: UpdateIncomeUseCase(repository: repo),
  deleteIncomeUseCase: DeleteIncomeUseCase(repository: repo),
  addSpendingUseCase: AddSpendingUseCase(repository: repo),
  updateSpendingUseCase: UpdateSpendingUseCase(repository: repo),
  deleteSpendingUseCase: DeleteSpendingUseCase(repository: repo),
  addSavingUseCase: AddSavingUseCase(repository: repo),
  updateSavingUseCase: UpdateSavingUseCase(repository: repo),
  deleteSavingUseCase: DeleteSavingUseCase(repository: repo),
  addContributionUseCase: AddContributionUseCase(repository: repo),
);

const user = UserEntity(id: 'u-1', firstName: 'Demo', lastName: 'Fox');

final income1 = IncomeEntity(
  id: 'i-1',
  type: IncomeType.salary,
  amount: 1000,
  date: DateTime(2026, 10, 10),
);
final income2 = IncomeEntity(
  id: 'i-2',
  type: IncomeType.freelance,
  amount: 300,
  date: DateTime(2026, 9, 30, 23, 59),
);
final spending1 = SpendingEntity(
  id: 's-1',
  category: SpendingCategory.food,
  amount: 50,
  date: DateTime(2026, 10, 1),
);
final spending2 = SpendingEntity(
  id: 's-2',
  category: SpendingCategory.shopping,
  amount: 70,
  date: DateTime(2026, 9, 15),
);
final saving1 = SavingEntity(
  id: 'g-1',
  category: SavingsCategory.vehicle,
  description: 'Car',
  totalAmount: 5000,
  savedAmount: 1000,
  deadline: DateTime(2027, 6, 1),
);
final saving2 = SavingEntity(
  id: 'g-2',
  category: SavingsCategory.education,
  description: 'Course',
  totalAmount: 800,
  savedAmount: 200,
  deadline: DateTime(2027, 1, 1),
);

final dashboard = DashboardEntity(
  user: user,
  incomes: [income1, income2],
  spendings: [spending1, spending2],
  savings: [saving1, saving2],
);

/// A loaded state, sorted the way the bloc keeps it.
final loaded = DashboardState(
  status: DashboardStatus.ready,
  user: user,
  incomes: [income1, income2],
  spendings: [spending1, spending2],
  savings: [saving2, saving1],
);

void main() {
  late MockRepository repo;

  setUpAll(() {
    registerFallbackValue(income1);
    registerFallbackValue(spending1);
    registerFallbackValue(saving1);
  });

  setUp(() => repo = MockRepository());

  group('fetch', () {
    blocTest<DashboardBloc, DashboardState>(
      'Started loads every list, sorted',
      setUp:
          () => when(
            () => repo.getDashboardData(),
          ).thenAnswer((_) async => Right(dashboard)),
      build: () => buildBloc(repo),
      act: (bloc) => bloc.add(const DashboardStarted()),
      expect:
          () => [const DashboardState(status: DashboardStatus.loading), loaded],
    );

    blocTest<DashboardBloc, DashboardState>(
      'a second fetch while loading is dropped',
      setUp:
          () => when(() => repo.getDashboardData()).thenAnswer((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return Right(dashboard);
          }),
      build: () => buildBloc(repo),
      act: (bloc) async {
        bloc.add(const DashboardStarted());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const DashboardRefreshed());
        bloc.add(const DashboardStarted());
      },
      wait: const Duration(milliseconds: 60),
      expect:
          () => [const DashboardState(status: DashboardStatus.loading), loaded],
      verify: (_) => verify(() => repo.getDashboardData()).called(1),
    );

    blocTest<DashboardBloc, DashboardState>(
      'a failed refresh keeps the existing data and sets loadError',
      setUp:
          () => when(
            () => repo.getDashboardData(),
          ).thenAnswer((_) async => const Left(Failure('Offline'))),
      build: () => buildBloc(repo),
      seed: () => loaded,
      act: (bloc) => bloc.add(const DashboardRefreshed()),
      expect:
          () => [
            loaded.copyWith(status: DashboardStatus.loading),
            loaded.copyWith(
              status: DashboardStatus.failure,
              loadError: () => 'Offline',
            ),
          ],
    );
  });

  group('mutations', () {
    blocTest<DashboardBloc, DashboardState>(
      'AddIncome inserts the server row in date order and touches nothing else',
      setUp: () {
        final saved = IncomeEntity(
          id: 'i-3',
          type: IncomeType.business,
          amount: 200,
          date: DateTime(2026, 10, 5),
        );
        when(
          () => repo.addIncome(entity: any(named: 'entity')),
        ).thenAnswer((_) async => Right(saved));
      },
      build: () => buildBloc(repo),
      seed: () => loaded,
      act:
          (bloc) => bloc.add(
            AddIncomeRequested(
              entity: IncomeEntity(
                type: IncomeType.business,
                amount: 200,
                date: DateTime(2026, 10, 5),
              ),
            ),
          ),
      verify: (bloc) {
        final s = bloc.state;
        expect(s.incomes.map((e) => e.id), ['i-1', 'i-3', 'i-2']);
        expect(s.spendings, loaded.spendings);
        expect(s.savings, loaded.savings);
        expect(s.user, loaded.user);
        expect(s.action?.kind, DashboardActionKind.added);
        expect(s.action?.scope, DashboardActionScope.income);
        verifyNever(() => repo.getDashboardData());
      },
    );

    blocTest<DashboardBloc, DashboardState>(
      'emits pending then result, each with a new action id',
      setUp: () {
        when(() => repo.addSpending(entity: any(named: 'entity'))).thenAnswer(
          (_) async => Right(
            SpendingEntity(
              id: 's-3',
              category: SpendingCategory.other,
              amount: 5,
              date: DateTime(2026, 10, 20),
            ),
          ),
        );
        when(
          () => repo.deleteSaving(id: 'g-1'),
        ).thenAnswer((_) async => const Right('g-1'));
      },
      build: () => buildBloc(repo),
      seed: () => loaded,
      act: (bloc) {
        bloc.add(
          AddSpendingRequested(
            entity: SpendingEntity(
              category: SpendingCategory.other,
              amount: 5,
              date: DateTime(2026, 10, 20),
            ),
          ),
        );
        bloc.add(const DeleteSavingRequested(id: 'g-1'));
      },
      expect:
          () => [
            isA<DashboardState>()
                .having(
                  (s) => s.action?.kind,
                  'kind',
                  DashboardActionKind.pending,
                )
                .having((s) => s.action?.id, 'id', 1),
            isA<DashboardState>()
                .having(
                  (s) => s.action?.kind,
                  'kind',
                  DashboardActionKind.added,
                )
                .having((s) => s.action?.id, 'id', 2)
                .having(
                  (s) => s.spendings.map((e) => e.id).toList(),
                  'spendings',
                  ['s-3', 's-1', 's-2'],
                )
                .having((s) => s.savings, 'savings', loaded.savings),
            isA<DashboardState>()
                .having(
                  (s) => s.action?.kind,
                  'kind',
                  DashboardActionKind.pending,
                )
                .having((s) => s.action?.id, 'id', 3),
            isA<DashboardState>()
                .having(
                  (s) => s.action?.kind,
                  'kind',
                  DashboardActionKind.deleted,
                )
                .having((s) => s.action?.id, 'id', 4)
                .having((s) => s.savings.map((e) => e.id).toList(), 'savings', [
                  'g-2',
                ])
                .having((s) => s.incomes, 'incomes', loaded.incomes)
                .having(
                  (s) => s.spendings.map((e) => e.id).toList(),
                  'spendings',
                  ['s-3', 's-1', 's-2'],
                ),
          ],
    );

    blocTest<DashboardBloc, DashboardState>(
      'mutations run one at a time',
      setUp: () {
        final first = Completer<Either<Failure, String>>();
        var calls = 0;
        when(() => repo.deleteIncome(id: any(named: 'id'))).thenAnswer((inv) {
          calls++;
          final id = inv.namedArguments[#id] as String;
          if (calls == 1) {
            Future<void>.delayed(
              const Duration(milliseconds: 20),
              () => first.complete(Right(id)),
            );
            return first.future;
          }
          // The second call must only start after the first finished.
          expect(first.isCompleted, isTrue);
          return Future.value(Right(id));
        });
      },
      build: () => buildBloc(repo),
      seed: () => loaded,
      act: (bloc) {
        bloc.add(const DeleteIncomeRequested(id: 'i-1'));
        bloc.add(const DeleteIncomeRequested(id: 'i-2'));
      },
      wait: const Duration(milliseconds: 60),
      verify: (bloc) {
        expect(bloc.state.incomes, isEmpty);
        expect(bloc.state.action?.id, 4);
      },
    );

    blocTest<DashboardBloc, DashboardState>(
      'UpdateSpending replaces the row and re-sorts by the new date',
      setUp: () {
        when(
          () => repo.updateSpending(entity: any(named: 'entity')),
        ).thenAnswer(
          (inv) async => Right(inv.namedArguments[#entity] as SpendingEntity),
        );
      },
      build: () => buildBloc(repo),
      seed: () => loaded,
      act:
          (bloc) => bloc.add(
            UpdateSpendingRequested(
              entity: spending2.copyWith(date: DateTime(2026, 10, 2)),
            ),
          ),
      verify: (bloc) {
        expect(bloc.state.spendings.map((e) => e.id), ['s-2', 's-1']);
        expect(bloc.state.spendings.first.date, DateTime(2026, 10, 2));
        expect(bloc.state.action?.kind, DashboardActionKind.updated);
      },
    );

    blocTest<DashboardBloc, DashboardState>(
      'AddSaving inserts by deadline; SavingContributed replaces the goal',
      setUp: () {
        when(() => repo.addSaving(entity: any(named: 'entity'))).thenAnswer(
          (inv) async => Right(
            (inv.namedArguments[#entity] as SavingEntity).copyWith(id: 'g-3'),
          ),
        );
        when(
          () => repo.addContribution(
            savingId: 'g-1',
            amount: 500,
            date: any(named: 'date'),
            note: any(named: 'note'),
          ),
        ).thenAnswer((_) async => Right(saving1.copyWith(savedAmount: 1500)));
      },
      build: () => buildBloc(repo),
      seed: () => loaded,
      act: (bloc) {
        bloc.add(
          AddSavingRequested(
            entity: SavingEntity(
              category: SavingsCategory.property,
              description: 'House',
              totalAmount: 10000,
              savedAmount: 0,
              deadline: DateTime(2027, 3, 1),
            ),
          ),
        );
        bloc.add(
          SavingContributed(
            savingId: 'g-1',
            amount: 500,
            date: DateTime(2026, 10, 18),
          ),
        );
      },
      verify: (bloc) {
        final s = bloc.state;
        expect(s.savings.map((e) => e.id), ['g-2', 'g-3', 'g-1']);
        expect(s.savings.last.savedAmount, 1500);
        expect(s.totalSaved, 200 + 0 + 1500);
        expect(s.incomes, loaded.incomes);
        expect(s.spendings, loaded.spendings);
        expect(s.action?.kind, DashboardActionKind.contributed);
        expect(s.action?.scope, DashboardActionScope.contribution);
      },
    );

    blocTest<DashboardBloc, DashboardState>(
      "an overdraw refused by the RPC is shown in the user's currency",
      setUp:
          () => when(
            () => repo.addContribution(
              savingId: 'g-1',
              amount: -600,
              date: any(named: 'date'),
              note: any(named: 'note'),
            ),
          ).thenAnswer(
            (_) async => const Left(
              Failure('Withdrawal of 600 exceeds the saved amount of 500.50'),
            ),
          ),
      build: () => buildBloc(repo),
      seed:
          () => loaded.copyWith(
            user: const UserEntity(
              id: 'u-1',
              firstName: 'Demo',
              lastName: 'Fox',
              currency: 'USD',
            ),
          ),
      act:
          (bloc) => bloc.add(
            SavingContributed(
              savingId: 'g-1',
              amount: -600,
              date: DateTime(2026, 10, 18),
            ),
          ),
      verify: (bloc) {
        expect(bloc.state.action?.kind, DashboardActionKind.failed);
        expect(
          bloc.state.action?.message,
          r'Withdrawal of $600 exceeds the saved amount of $500.50',
        );
        expect(bloc.state.savings, loaded.savings);
      },
    );

    blocTest<DashboardBloc, DashboardState>(
      'a failure reports a failed action and keeps the data',
      setUp:
          () => when(
            () => repo.addIncome(entity: any(named: 'entity')),
          ).thenAnswer(
            (_) async => const Left(Failure('Some values are invalid')),
          ),
      build: () => buildBloc(repo),
      seed: () => loaded,
      act: (bloc) => bloc.add(AddIncomeRequested(entity: income1)),
      expect:
          () => [
            loaded.copyWith(
              action:
                  () => const DashboardAction(
                    id: 1,
                    kind: DashboardActionKind.pending,
                    scope: DashboardActionScope.income,
                    message: 'Adding income',
                  ),
            ),
            loaded.copyWith(
              action:
                  () => const DashboardAction(
                    id: 2,
                    kind: DashboardActionKind.failed,
                    scope: DashboardActionScope.income,
                    message: 'Some values are invalid',
                  ),
            ),
          ],
      verify: (bloc) {
        expect(bloc.state.action!.message, isNot(contains('Instance of')));
      },
    );

    blocTest<DashboardBloc, DashboardState>(
      'UserUpdated replaces only the user',
      build: () => buildBloc(repo),
      seed: () => loaded,
      act:
          (bloc) => bloc.add(
            const UserUpdated(UserEntity(id: 'u-1', firstName: 'Renamed')),
          ),
      expect:
          () => [
            loaded.copyWith(
              user: const UserEntity(id: 'u-1', firstName: 'Renamed'),
            ),
          ],
    );

    blocTest<DashboardBloc, DashboardState>(
      'UserUpdated before the first load is ignored (Home keeps its spinner)',
      build: () => buildBloc(repo),
      act:
          (bloc) => bloc.add(
            const UserUpdated(UserEntity(id: 'u-1', firstName: 'Early')),
          ),
      expect: () => <DashboardState>[],
    );
  });

  group('each change patches only its own list', () {
    final cases = <
      (
        String,
        DashboardEvent,
        DashboardActionScope,
        DashboardActionKind,
        void Function(),
        void Function(DashboardState),
      )
    >[
      (
        'UpdateIncome',
        UpdateIncomeRequested(entity: income2.copyWith(amount: 999)),
        DashboardActionScope.income,
        DashboardActionKind.updated,
        () => when(
          () => repo.updateIncome(entity: any(named: 'entity')),
        ).thenAnswer(
          (inv) async => Right(inv.namedArguments[#entity] as IncomeEntity),
        ),
        (s) {
          expect(s.incomes.map((e) => e.id), ['i-1', 'i-2']);
          expect(s.incomes.last.amount, 999);
          expect(s.spendings, loaded.spendings);
          expect(s.savings, loaded.savings);
        },
      ),
      (
        'DeleteIncome',
        const DeleteIncomeRequested(id: 'i-1'),
        DashboardActionScope.income,
        DashboardActionKind.deleted,
        () => when(
          () => repo.deleteIncome(id: 'i-1'),
        ).thenAnswer((_) async => const Right('i-1')),
        (s) {
          expect(s.incomes.map((e) => e.id), ['i-2']);
          expect(s.spendings, loaded.spendings);
          expect(s.savings, loaded.savings);
        },
      ),
      (
        'UpdateSpending',
        UpdateSpendingRequested(entity: spending1.copyWith(amount: 51)),
        DashboardActionScope.spending,
        DashboardActionKind.updated,
        () => when(
          () => repo.updateSpending(entity: any(named: 'entity')),
        ).thenAnswer(
          (inv) async => Right(inv.namedArguments[#entity] as SpendingEntity),
        ),
        (s) {
          expect(s.spendings.map((e) => e.id), ['s-1', 's-2']);
          expect(s.spendings.first.amount, 51);
          expect(s.incomes, loaded.incomes);
          expect(s.savings, loaded.savings);
        },
      ),
      (
        'DeleteSpending',
        const DeleteSpendingRequested(id: 's-2'),
        DashboardActionScope.spending,
        DashboardActionKind.deleted,
        () => when(
          () => repo.deleteSpending(id: 's-2'),
        ).thenAnswer((_) async => const Right('s-2')),
        (s) {
          expect(s.spendings.map((e) => e.id), ['s-1']);
          expect(s.incomes, loaded.incomes);
          expect(s.savings, loaded.savings);
        },
      ),
      (
        'UpdateSaving',
        UpdateSavingRequested(
          entity: saving2.copyWith(deadline: DateTime(2027, 12, 1)),
        ),
        DashboardActionScope.saving,
        DashboardActionKind.updated,
        () => when(
          () => repo.updateSaving(entity: any(named: 'entity')),
        ).thenAnswer(
          (inv) async => Right(inv.namedArguments[#entity] as SavingEntity),
        ),
        (s) {
          // Re-sorted by the new deadline.
          expect(s.savings.map((e) => e.id), ['g-1', 'g-2']);
          expect(s.incomes, loaded.incomes);
          expect(s.spendings, loaded.spendings);
        },
      ),
    ];

    for (final (name, event, scope, kind, stub, check) in cases) {
      blocTest<DashboardBloc, DashboardState>(
        '$name patches its list with the server row, nothing else',
        setUp: stub,
        build: () => buildBloc(repo),
        seed: () => loaded,
        act: (bloc) => bloc.add(event),
        verify: (bloc) {
          final s = bloc.state;
          check(s);
          expect(s.user, loaded.user);
          expect(s.status, DashboardStatus.ready);
          expect(s.action?.kind, kind);
          expect(s.action?.scope, scope);
          expect(s.action?.id, 2);
          verifyNever(() => repo.getDashboardData());
        },
      );
    }
  });

  group('failure messages', () {
    for (final raw in ["Instance of 'PostgrestException'", '', '   ']) {
      blocTest<DashboardBloc, DashboardState>(
        'a failed change with message "$raw" shows the generic message',
        setUp:
            () => when(
              () => repo.addIncome(entity: any(named: 'entity')),
            ).thenAnswer((_) async => Left(Failure(raw))),
        build: () => buildBloc(repo),
        seed: () => loaded,
        act: (bloc) => bloc.add(AddIncomeRequested(entity: income1)),
        verify: (bloc) {
          expect(bloc.state.action?.kind, DashboardActionKind.failed);
          expect(bloc.state.action?.message, Failure.genericMessage);
        },
      );

      blocTest<DashboardBloc, DashboardState>(
        'a failed fetch with message "$raw" shows the generic message',
        setUp:
            () => when(
              () => repo.getDashboardData(),
            ).thenAnswer((_) async => Left(Failure(raw))),
        build: () => buildBloc(repo),
        act: (bloc) => bloc.add(const DashboardStarted()),
        verify: (bloc) {
          expect(bloc.state.status, DashboardStatus.failure);
          expect(bloc.state.loadError, Failure.genericMessage);
        },
      );
    }
  });

  group('fetch racing mutations', () {
    final newIncome = IncomeEntity(
      id: 'i-new',
      type: IncomeType.business,
      amount: 200,
      date: DateTime(2026, 10, 12),
    );

    blocTest<DashboardBloc, DashboardState>(
      'a refresh in flight during an add keeps the added row',
      setUp: () {
        final held = Completer<Either<Failure, DashboardEntity>>();
        var calls = 0;
        when(() => repo.getDashboardData()).thenAnswer((_) {
          calls++;
          if (calls == 1) return held.future;
          // The re-fetch sees the server state after the add.
          return Future.value(
            Right(
              DashboardEntity(
                user: user,
                incomes: [income1, income2, newIncome],
                spendings: [spending1, spending2],
                savings: [saving1, saving2],
              ),
            ),
          );
        });
        when(() => repo.addIncome(entity: any(named: 'entity'))).thenAnswer((
          _,
        ) async {
          // The add finishes first; then the old snapshot arrives.
          Future<void>.delayed(
            const Duration(milliseconds: 10),
            () => held.complete(Right(dashboard)),
          );
          return Right(newIncome);
        });
      },
      build: () => buildBloc(repo),
      seed: () => loaded,
      act: (bloc) async {
        bloc.add(const DashboardRefreshed());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          AddIncomeRequested(
            entity: IncomeEntity(
              type: newIncome.type,
              amount: newIncome.amount,
              date: newIncome.date,
            ),
          ),
        );
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final s = bloc.state;
        expect(s.incomes.map((e) => e.id), ['i-new', 'i-1', 'i-2']);
        expect(s.status, DashboardStatus.ready);
        expect(s.action?.kind, DashboardActionKind.added);
        verify(() => repo.getDashboardData()).called(2);
      },
    );

    final fetches = <Completer<Either<Failure, DashboardEntity>>>[];
    blocTest<DashboardBloc, DashboardState>(
      'a fetch that keeps racing mutations never drops the patched rows',
      setUp: () {
        fetches.clear();
        when(() => repo.getDashboardData()).thenAnswer((_) {
          final c = Completer<Either<Failure, DashboardEntity>>();
          fetches.add(c);
          return c.future;
        });
        when(
          () => repo.deleteIncome(id: any(named: 'id')),
        ).thenAnswer((inv) async => Right(inv.namedArguments[#id] as String));
      },
      build: () => buildBloc(repo),
      seed: () => loaded,
      act: (bloc) async {
        bloc.add(const DashboardRefreshed());
        for (var i = 0; i < 3; i++) {
          await Future<void>.delayed(Duration.zero);
          // A delete lands while each attempt is in flight, then the attempt
          // returns a snapshot that still has the row.
          bloc.add(const DeleteIncomeRequested(id: 'i-1'));
          await Future<void>.delayed(Duration.zero);
          fetches[i].complete(Right(dashboard));
        }
      },
      verify: (bloc) {
        expect(fetches, hasLength(3));
        expect(bloc.state.incomes.map((e) => e.id), ['i-2']);
        expect(bloc.state.status, DashboardStatus.ready);
      },
    );

    blocTest<DashboardBloc, DashboardState>(
      'a profile edit during a fetch keeps the new name',
      setUp: () {
        when(() => repo.getDashboardData()).thenAnswer((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return Right(dashboard);
        });
      },
      build: () => buildBloc(repo),
      seed: () => loaded,
      act: (bloc) async {
        bloc.add(const DashboardRefreshed());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const UserUpdated(UserEntity(id: 'u-1', firstName: 'Renamed')),
        );
      },
      wait: const Duration(milliseconds: 30),
      verify: (bloc) {
        expect(bloc.state.user?.firstName, 'Renamed');
        expect(bloc.state.status, DashboardStatus.ready);
      },
    );
  });

  group('computed totals', () {
    test('all-time balance, saved and recent lists', () {
      expect(loaded.totalBalance, 1300 - 120);
      expect(loaded.totalSaved, 1200);
      expect(loaded.recentIncomes(1), [income1]);
      expect(loaded.recentSpendings(5), [spending1, spending2]);
    });

    test('month totals respect calendar month boundaries (local time)', () {
      final state = loaded.copyWith(
        incomes: [
          IncomeEntity(
            id: 'a',
            type: IncomeType.other,
            amount: 1,
            date: DateTime(2026, 11, 1), // next month, first instant
          ),
          IncomeEntity(
            id: 'b',
            type: IncomeType.other,
            amount: 10,
            date: DateTime(2026, 10, 31, 23, 59, 59), // last instant
          ),
          IncomeEntity(
            id: 'c',
            type: IncomeType.other,
            amount: 100,
            date: DateTime(2026, 10, 1), // first instant
          ),
          IncomeEntity(
            id: 'd',
            type: IncomeType.other,
            amount: 1000,
            date: DateTime(2026, 9, 30, 23, 59, 59), // previous month
          ),
          IncomeEntity(
            id: 'e',
            type: IncomeType.other,
            amount: 10000,
            date: DateTime(2025, 10, 15), // same month, last year
          ),
        ],
      );
      final now = DateTime(2026, 10, 18, 12);
      expect(state.monthIncomeAt(now), 110);
      expect(loaded.monthSpendingAt(now), 50);
      expect(loaded.monthIncomeAt(DateTime(2026, 9, 1)), 300);
    });

    test('an empty state has zero totals and no data', () {
      const state = DashboardState();
      expect(state.hasData, isFalse);
      expect(state.totalBalance, 0);
      expect(state.monthIncome, 0);
      expect(state.monthSpending, 0);
      expect(state.recentIncomes(), isEmpty);
    });
  });
}
