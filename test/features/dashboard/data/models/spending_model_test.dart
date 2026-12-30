import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/data/models/spending_model.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

void main() {
  Map<String, dynamic> row({
    Object? amount = 799.99,
    Object? category = 'Food',
  }) => {
    'id': 's-1',
    'user_id': 'u-1',
    'category': category,
    'amount': amount,
    'description': 'Groceries',
    'date': '2026-10-02T18:00:00+00:00',
  };

  group('SpendingModel.fromSupabase', () {
    test('reads a numeric amount', () {
      final m = SpendingModel.fromSupabase(spendingData: row());
      expect(m.id, 's-1');
      expect(m.category, SpendingCategory.food);
      expect(m.amount, 799.99);
      expect(m.description, 'Groceries');
      expect(m.date, DateTime.utc(2026, 10, 2, 18).toLocal());
    });

    test('reads a string amount', () {
      expect(
        SpendingModel.fromSupabase(spendingData: row(amount: '45.10')).amount,
        45.10,
      );
    });

    test('accepts a null description', () {
      final data = row()..['description'] = null;
      expect(
        SpendingModel.fromSupabase(spendingData: data).description,
        isNull,
      );
    });

    test('unknown category reads as other', () {
      expect(
        SpendingModel.fromSupabase(
          spendingData: row(category: 'Travel'),
        ).category,
        SpendingCategory.other,
      );
    });
  });

  group('SpendingModel json', () {
    final model = SpendingModel(
      id: 's-1',
      category: SpendingCategory.transportation,
      amount: 120,
      description: null,
      date: DateTime.utc(2026, 10, 17, 8, 30),
    );

    test('toInsertJson writes exactly the spendings columns', () {
      final json = model.toInsertJson();
      expect(json.keys.toSet(), {'category', 'amount', 'description', 'date'});
      expect(json['category'], 'Transportation');
      expect(json['amount'], 120);
      expect(json['description'], isNull);
      expect(json['date'], '2026-10-17T08:30:00.000Z');
    });

    test('toUpdateJson writes the same columns', () {
      expect(model.toUpdateJson(), model.toInsertJson());
    });
  });

  group('SpendingCategory', () {
    const dbValues = {
      SpendingCategory.food: 'Food',
      SpendingCategory.transportation: 'Transportation',
      SpendingCategory.entertainment: 'Entertainment',
      SpendingCategory.shopping: 'Shopping',
      SpendingCategory.other: 'Other',
    };

    for (final category in SpendingCategory.values) {
      test('${category.name} round-trips and has a label', () {
        expect(category.toSupabase(), dbValues[category]);
        expect(
          SpendingCategoryMapper.fromSupabase(category.toSupabase()),
          category,
        );
        expect(category.label, isNotEmpty);
      });
    }
  });
}
