import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_contribution_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_contributions_use_case.dart';

class MockRepository extends Mock implements DashboardRepository {}

void main() {
  late MockRepository repo;
  final date = DateTime(2026, 10, 17);
  final saving = SavingEntity(
    id: 'g-1',
    category: SavingsCategory.other,
    description: 'Fund',
    totalAmount: 100,
    savedAmount: 20,
    deadline: date,
  );

  setUp(() => repo = MockRepository());

  test(
    'AddIncomeUseCase forwards the entity and returns the saved one',
    () async {
      final unsaved = IncomeEntity(
        type: IncomeType.salary,
        amount: 1,
        date: date,
      );
      final saved = unsaved.copyWith(id: 'i-1');
      when(
        () => repo.addIncome(entity: unsaved),
      ).thenAnswer((_) async => Right(saved));
      expect(
        await AddIncomeUseCase(repository: repo)(unsaved),
        Right<Failure, IncomeEntity>(saved),
      );
    },
  );

  test('DeleteSavingUseCase takes an id', () async {
    when(
      () => repo.deleteSaving(id: 'g-1'),
    ).thenAnswer((_) async => const Left(Failure('Not found')));
    expect(
      await DeleteSavingUseCase(repository: repo)('g-1'),
      const Left<Failure, String>(Failure('Not found')),
    );
  });

  test('FetchContributionsUseCase takes a saving id', () async {
    final list = [
      SavingContributionEntity(savingId: 'g-1', amount: 5, date: date),
    ];
    when(
      () => repo.getContributions(savingId: 'g-1'),
    ).thenAnswer((_) async => Right(list));
    final result = await FetchContributionsUseCase(repository: repo)('g-1');
    expect(result.getOrElse((_) => []), list);
  });

  test('AddContributionUseCase forwards its params', () async {
    when(
      () => repo.addContribution(
        savingId: 'g-1',
        amount: 10,
        date: date,
        note: 'Bonus',
      ),
    ).thenAnswer((_) async => Right(saving));
    final result = await AddContributionUseCase(repository: repo)(
      AddContributionParams(
        savingId: 'g-1',
        amount: 10,
        date: date,
        note: 'Bonus',
      ),
    );
    expect(result, Right<Failure, SavingEntity>(saving));
  });
}
