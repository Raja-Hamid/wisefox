import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:wisefox/features/dashboard/data/models/dashboard_model.dart';
import 'package:wisefox/features/dashboard/data/models/income_model.dart';
import 'package:wisefox/features/dashboard/data/models/saving_contribution_model.dart';
import 'package:wisefox/features/dashboard/data/models/saving_model.dart';
import 'package:wisefox/features/dashboard/data/models/spending_model.dart';
import 'package:wisefox/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

class MockDataSource extends Mock implements DashboardRemoteDataSource {}

void main() {
  late MockDataSource ds;
  late DashboardRepositoryImpl repo;

  final date = DateTime(2026, 10, 17);
  final income = IncomeModel(
    id: 'i-1',
    type: IncomeType.salary,
    amount: 100,
    date: date,
  );
  final spending = SpendingModel(
    id: 's-1',
    category: SpendingCategory.food,
    amount: 50,
    date: date,
  );
  final saving = SavingModel(
    id: 'g-1',
    category: SavingsCategory.vehicle,
    description: 'Car',
    totalAmount: 1000,
    savedAmount: 10,
    deadline: date,
  );
  final contribution = SavingContributionModel(
    id: 'c-1',
    savingId: 'g-1',
    amount: 5,
    date: date,
  );
  const failure = ServerException(message: 'Not found');

  setUpAll(() {
    registerFallbackValue(income);
    registerFallbackValue(spending);
    registerFallbackValue(saving);
    registerFallbackValue(date);
  });

  setUp(() {
    ds = MockDataSource();
    repo = DashboardRepositoryImpl(remoteDataSource: ds);
  });

  /// Expects [result] to be a Right holding [value].
  void expectRight<T>(Either<Failure, T> result, Object? value) {
    expect(result, isA<Right<Failure, T>>());
    expect(result.getOrElse((_) => throw StateError('left')), value);
  }

  void expectLeft<T>(Either<Failure, T> result, String message) {
    expect(result, Left<Failure, T>(Failure(message)));
  }

  group('getDashboardData', () {
    final dashboard = DashboardModel(
      user: const UserEntity(id: 'u-1'),
      incomes: [income],
      spendings: [spending],
      savings: [saving],
    );

    test('success', () async {
      when(() => ds.getDashboardData()).thenAnswer((_) async => dashboard);
      expectRight(await repo.getDashboardData(), dashboard);
    });

    test('ServerException becomes a Failure with its message', () async {
      when(() => ds.getDashboardData()).thenThrow(failure);
      expectLeft(await repo.getDashboardData(), 'Not found');
    });

    test('any other error becomes a friendly Failure', () async {
      when(() => ds.getDashboardData()).thenThrow(const FormatException('x'));
      expectLeft(await repo.getDashboardData(), ErrorMessages.unexpectedData);

      when(() => ds.getDashboardData()).thenThrow(StateError('boom'));
      expectLeft(await repo.getDashboardData(), ErrorMessages.generic);
    });
  });

  group('incomes', () {
    test('getIncomes success / failure', () async {
      when(() => ds.getIncomes()).thenAnswer((_) async => [income]);
      expectRight(await repo.getIncomes(), [income]);
      when(() => ds.getIncomes()).thenThrow(failure);
      expectLeft(await repo.getIncomes(), 'Not found');
    });

    test('addIncome returns the saved entity', () async {
      final unsaved = IncomeEntity(
        type: IncomeType.freelance,
        amount: 10,
        date: date,
      );
      when(
        () => ds.addIncome(income: any(named: 'income')),
      ).thenAnswer((_) async => income);

      expectRight(await repo.addIncome(entity: unsaved), income);
      final sent =
          verify(
                () => ds.addIncome(income: captureAny(named: 'income')),
              ).captured.single
              as IncomeModel;
      expect(sent.toEntity(), unsaved);
    });

    test('updateIncome success / failure', () async {
      when(
        () => ds.updateIncome(income: any(named: 'income')),
      ).thenAnswer((_) async => income);
      expectRight(await repo.updateIncome(entity: income), income);
      when(
        () => ds.updateIncome(income: any(named: 'income')),
      ).thenThrow(failure);
      expectLeft(await repo.updateIncome(entity: income), 'Not found');
    });

    test('deleteIncome returns the deleted id / failure', () async {
      when(() => ds.deleteIncome(id: 'i-1')).thenAnswer((_) async => 'i-1');
      expectRight(await repo.deleteIncome(id: 'i-1'), 'i-1');
      when(() => ds.deleteIncome(id: 'i-1')).thenThrow(failure);
      expectLeft(await repo.deleteIncome(id: 'i-1'), 'Not found');
    });
  });

  group('spendings', () {
    test('getSpendings success / failure', () async {
      when(() => ds.getSpendings()).thenAnswer((_) async => [spending]);
      expectRight(await repo.getSpendings(), [spending]);
      when(() => ds.getSpendings()).thenThrow(failure);
      expectLeft(await repo.getSpendings(), 'Not found');
    });

    test('addSpending / updateSpending return the saved entity', () async {
      when(
        () => ds.addSpending(spending: any(named: 'spending')),
      ).thenAnswer((_) async => spending);
      when(
        () => ds.updateSpending(spending: any(named: 'spending')),
      ).thenAnswer((_) async => spending);
      expectRight(await repo.addSpending(entity: spending), spending);
      expectRight(await repo.updateSpending(entity: spending), spending);
    });

    test('addSpending failure', () async {
      when(
        () => ds.addSpending(spending: any(named: 'spending')),
      ).thenThrow(const ServerException(message: ErrorMessages.invalidValues));
      expectLeft(
        await repo.addSpending(entity: spending),
        ErrorMessages.invalidValues,
      );
    });

    test('deleteSpending success / failure', () async {
      when(() => ds.deleteSpending(id: 's-1')).thenAnswer((_) async => 's-1');
      expectRight(await repo.deleteSpending(id: 's-1'), 's-1');
      when(() => ds.deleteSpending(id: 's-1')).thenThrow(failure);
      expectLeft(await repo.deleteSpending(id: 's-1'), 'Not found');
    });
  });

  group('savings', () {
    test('getSavings success / failure', () async {
      when(() => ds.getSavings()).thenAnswer((_) async => [saving]);
      expectRight(await repo.getSavings(), [saving]);
      when(() => ds.getSavings()).thenThrow(failure);
      expectLeft(await repo.getSavings(), 'Not found');
    });

    test('addSaving / updateSaving return the saved entity', () async {
      when(
        () => ds.addSaving(saving: any(named: 'saving')),
      ).thenAnswer((_) async => saving);
      when(
        () => ds.updateSaving(saving: any(named: 'saving')),
      ).thenAnswer((_) async => saving);
      expectRight(await repo.addSaving(entity: saving), saving);
      expectRight(await repo.updateSaving(entity: saving), saving);
    });

    test('updateSaving failure', () async {
      when(
        () => ds.updateSaving(saving: any(named: 'saving')),
      ).thenThrow(failure);
      expectLeft(await repo.updateSaving(entity: saving), 'Not found');
    });

    test('deleteSaving success / failure', () async {
      when(() => ds.deleteSaving(id: 'g-1')).thenAnswer((_) async => 'g-1');
      expectRight(await repo.deleteSaving(id: 'g-1'), 'g-1');
      when(() => ds.deleteSaving(id: 'g-1')).thenThrow(failure);
      expectLeft(await repo.deleteSaving(id: 'g-1'), 'Not found');
    });

    test('getContributions success / failure', () async {
      when(
        () => ds.getContributions(savingId: 'g-1'),
      ).thenAnswer((_) async => [contribution]);
      expectRight(await repo.getContributions(savingId: 'g-1'), [contribution]);
      when(() => ds.getContributions(savingId: 'g-1')).thenThrow(failure);
      expectLeft(await repo.getContributions(savingId: 'g-1'), 'Not found');
    });

    test('addContribution passes arguments and returns the goal', () async {
      when(
        () => ds.addContribution(
          savingId: 'g-1',
          amount: -5,
          date: date,
          note: 'oops',
        ),
      ).thenAnswer((_) async => saving);
      expectRight(
        await repo.addContribution(
          savingId: 'g-1',
          amount: -5,
          date: date,
          note: 'oops',
        ),
        saving,
      );
    });

    test('addContribution failure', () async {
      when(
        () => ds.addContribution(
          savingId: any(named: 'savingId'),
          amount: any(named: 'amount'),
          date: date,
          note: any(named: 'note'),
        ),
      ).thenThrow(const ServerException(message: 'Withdrawal too large'));
      expectLeft(
        await repo.addContribution(savingId: 'g-1', amount: -1e6, date: date),
        'Withdrawal too large',
      );
    });
  });

  group('every CRUD and contribution method', () {
    // (stub the datasource call, run the repository call)
    final cases =
        <String, (Future<Object?> Function(), Future<Object> Function())>{
          'getIncomes': (() => ds.getIncomes(), () => repo.getIncomes()),
          'addIncome': (
            () => ds.addIncome(income: any(named: 'income')),
            () => repo.addIncome(entity: income),
          ),
          'updateIncome': (
            () => ds.updateIncome(income: any(named: 'income')),
            () => repo.updateIncome(entity: income),
          ),
          'deleteIncome': (
            () => ds.deleteIncome(id: any(named: 'id')),
            () => repo.deleteIncome(id: 'i-1'),
          ),
          'getSpendings': (() => ds.getSpendings(), () => repo.getSpendings()),
          'addSpending': (
            () => ds.addSpending(spending: any(named: 'spending')),
            () => repo.addSpending(entity: spending),
          ),
          'updateSpending': (
            () => ds.updateSpending(spending: any(named: 'spending')),
            () => repo.updateSpending(entity: spending),
          ),
          'deleteSpending': (
            () => ds.deleteSpending(id: any(named: 'id')),
            () => repo.deleteSpending(id: 's-1'),
          ),
          'getSavings': (() => ds.getSavings(), () => repo.getSavings()),
          'addSaving': (
            () => ds.addSaving(saving: any(named: 'saving')),
            () => repo.addSaving(entity: saving),
          ),
          'updateSaving': (
            () => ds.updateSaving(saving: any(named: 'saving')),
            () => repo.updateSaving(entity: saving),
          ),
          'deleteSaving': (
            () => ds.deleteSaving(id: any(named: 'id')),
            () => repo.deleteSaving(id: 'g-1'),
          ),
          'getContributions': (
            () => ds.getContributions(savingId: any(named: 'savingId')),
            () => repo.getContributions(savingId: 'g-1'),
          ),
          'addContribution': (
            () => ds.addContribution(
              savingId: any(named: 'savingId'),
              amount: any(named: 'amount'),
              date: any(named: 'date'),
              note: any(named: 'note'),
            ),
            () => repo.addContribution(savingId: 'g-1', amount: 5, date: date),
          ),
        };

    for (final MapEntry(key: name, value: (stub, act)) in cases.entries) {
      group(name, () {
        test('ServerException becomes a Failure with its message', () async {
          when(stub).thenThrow(failure);
          expect(
            await act(),
            isA<Left<Failure, Object?>>().having(
              (l) => l.value,
              'failure',
              const Failure('Not found'),
            ),
          );
        });

        test('any other error becomes the generic Failure', () async {
          when(stub).thenThrow(StateError('boom'));
          expect(
            await act(),
            isA<Left<Failure, Object?>>().having(
              (l) => l.value,
              'failure',
              const Failure(ErrorMessages.generic),
            ),
          );
        });
      });
    }
  });
}
