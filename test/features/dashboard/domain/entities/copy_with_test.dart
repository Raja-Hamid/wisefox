import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

void main() {
  final date = DateTime(2026, 10, 17);

  test('IncomeEntity.copyWith keeps, replaces and clears description', () {
    final income = IncomeEntity(
      id: 'i-1',
      type: IncomeType.salary,
      amount: 10,
      description: 'old',
      date: date,
    );
    expect(income.copyWith(amount: 20).description, 'old');
    expect(income.copyWith(description: () => 'new').description, 'new');
    expect(income.copyWith(description: () => null).description, isNull);
  });

  test('SpendingEntity.copyWith keeps, replaces and clears description', () {
    final spending = SpendingEntity(
      id: 's-1',
      category: SpendingCategory.food,
      amount: 10,
      description: 'old',
      date: date,
    );
    expect(spending.copyWith(amount: 20).description, 'old');
    expect(spending.copyWith(description: () => 'new').description, 'new');
    expect(spending.copyWith(description: () => null).description, isNull);
  });

  test('SavingContributionEntity.copyWith keeps, replaces and clears note', () {
    final contribution = SavingContributionEntity(
      savingId: 'g-1',
      amount: 5,
      date: date,
      note: 'old',
    );
    expect(contribution.copyWith(amount: 6).note, 'old');
    expect(contribution.copyWith(note: () => 'new').note, 'new');
    expect(contribution.copyWith(note: () => null).note, isNull);
  });
}
