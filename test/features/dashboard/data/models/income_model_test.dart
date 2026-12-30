import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/data/models/income_model.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';

void main() {
  Map<String, dynamic> row({
    Object? amount = 1500.5,
    Object? type = 'Salary',
  }) => {
    'id': 'i-1',
    'user_id': 'u-1',
    'type': type,
    'amount': amount,
    'description': 'October pay',
    'date': '2026-10-01T09:30:00+00:00',
    'created_at': '2026-10-01T09:30:00+00:00',
    'updated_at': '2026-10-01T09:30:00+00:00',
  };

  group('IncomeModel.fromSupabase', () {
    test('reads a numeric amount', () {
      final m = IncomeModel.fromSupabase(incomeData: row());
      expect(m.id, 'i-1');
      expect(m.type, IncomeType.salary);
      expect(m.amount, 1500.5);
      expect(m.description, 'October pay');
      expect(m.date, DateTime.utc(2026, 10, 1, 9, 30).toLocal());
      expect(m.date.isUtc, isFalse);
    });

    test('reads an integer amount', () {
      expect(
        IncomeModel.fromSupabase(incomeData: row(amount: 20)).amount,
        20.0,
      );
    });

    test('reads a string amount', () {
      expect(
        IncomeModel.fromSupabase(incomeData: row(amount: '1234.56')).amount,
        1234.56,
      );
    });

    test('accepts a null description', () {
      final data = row()..['description'] = null;
      expect(IncomeModel.fromSupabase(incomeData: data).description, isNull);
    });

    test('unknown or missing type reads as other', () {
      expect(
        IncomeModel.fromSupabase(incomeData: row(type: 'Lottery')).type,
        IncomeType.other,
      );
      expect(
        IncomeModel.fromSupabase(incomeData: row(type: null)).type,
        IncomeType.other,
      );
    });

    test('a missing date throws FormatException', () {
      final data = row()..['date'] = null;
      expect(
        () => IncomeModel.fromSupabase(incomeData: data),
        throwsFormatException,
      );
    });
  });

  group('IncomeModel json', () {
    final model = IncomeModel(
      id: 'i-1',
      type: IncomeType.pocketMoney,
      amount: 250,
      description: 'Gift',
      date: DateTime.utc(2026, 10, 17, 8, 30),
    );

    test('toInsertJson writes exactly the incomes columns', () {
      final json = model.toInsertJson();
      expect(json.keys.toSet(), {'type', 'amount', 'description', 'date'});
      expect(json['type'], 'Pocket Money');
      expect(json['amount'], 250);
      expect(json['description'], 'Gift');
      expect(json['date'], '2026-10-17T08:30:00.000Z');
      expect(json.containsKey('user_id'), isFalse);
      expect(json.containsKey('id'), isFalse);
    });

    test('toUpdateJson writes the same columns', () {
      expect(model.toUpdateJson(), model.toInsertJson());
    });

    test('a local date is written as UTC', () {
      final local = DateTime(2026, 10, 17, 23, 15);
      final json =
          IncomeModel.fromEntity(
            entity: model.copyWith(date: local),
          ).toInsertJson();
      expect(DateTime.parse(json['date']).isAtSameMomentAs(local), isTrue);
      expect((json['date'] as String).endsWith('Z'), isTrue);
    });

    test('round-trips through toInsertJson and fromSupabase', () {
      final back = IncomeModel.fromSupabase(
        incomeData: {'id': 'i-1', ...model.toInsertJson()},
      );
      expect(
        back.toEntity(),
        model.toEntity().copyWith(date: model.date.toLocal()),
      );
    });
  });

  group('IncomeType', () {
    const dbValues = {
      IncomeType.salary: 'Salary',
      IncomeType.business: 'Business',
      IncomeType.freelance: 'Freelance',
      IncomeType.pocketMoney: 'Pocket Money',
      IncomeType.other: 'Other',
    };

    test('matches incomes_type_check exactly', () {
      expect(IncomeType.values.map((t) => t.toSupabase()).toSet(), {
        ...dbValues.values,
      });
    });

    for (final type in IncomeType.values) {
      test('${type.name} round-trips and has a label', () {
        expect(type.toSupabase(), dbValues[type]);
        expect(IncomeTypeMapper.fromSupabase(type.toSupabase()), type);
        expect(type.label, isNotEmpty);
      });
    }
  });
}
