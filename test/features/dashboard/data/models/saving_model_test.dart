import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/data/models/saving_model.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';

void main() {
  Map<String, dynamic> row({
    Object? total = 300000,
    Object? saved = 45000.5,
    Object? category = 'Electronic Gadget',
  }) => {
    'id': 'g-1',
    'user_id': 'u-1',
    'category': category,
    'description': 'MacBook Air',
    'total_amount': total,
    'saved_amount': saved,
    'deadline': '2027-02-17',
  };

  group('SavingModel.fromSupabase', () {
    test('reads numeric amounts and a date-only deadline', () {
      final m = SavingModel.fromSupabase(savingData: row());
      expect(m.id, 'g-1');
      expect(m.category, SavingsCategory.electronicGadget);
      expect(m.description, 'MacBook Air');
      expect(m.totalAmount, 300000.0);
      expect(m.savedAmount, 45000.5);
      expect(m.deadline, DateTime(2027, 2, 17));
    });

    test('reads string amounts', () {
      final m = SavingModel.fromSupabase(
        savingData: row(total: '1000.00', saved: '0'),
      );
      expect(m.totalAmount, 1000.0);
      expect(m.savedAmount, 0.0);
    });

    test('unknown category reads as other', () {
      expect(
        SavingModel.fromSupabase(savingData: row(category: 'Holiday')).category,
        SavingsCategory.other,
      );
    });

    test('every category written by toSupabase reads back unchanged', () {
      for (final c in SavingsCategory.values) {
        final m = SavingModel.fromSupabase(
          savingData: row(category: c.toSupabase()),
        );
        expect(m.category, c);
      }
    });
  });

  group('SavingModel json', () {
    final model = SavingModel(
      id: 'g-1',
      category: SavingsCategory.vehicle,
      description: 'Car',
      totalAmount: 2000000,
      savedAmount: 100,
      deadline: DateTime(2027, 1, 5, 23, 59),
    );

    test('toInsertJson writes exactly the savings columns', () {
      final json = model.toInsertJson();
      expect(json.keys.toSet(), {
        'category',
        'description',
        'total_amount',
        'saved_amount',
        'deadline',
      });
      expect(json['category'], 'Vehicle');
      expect(json['total_amount'], 2000000);
      expect(json['saved_amount'], 100);
      expect(json['deadline'], '2027-01-05');
    });

    test('toUpdateJson leaves out saved_amount', () {
      final json = model.toUpdateJson();
      expect(json.keys.toSet(), {
        'category',
        'description',
        'total_amount',
        'deadline',
      });
    });

    test('deadline round-trips to the same calendar day', () {
      final back = SavingModel.fromSupabase(
        savingData: {'id': 'g-1', ...model.toInsertJson()},
      );
      expect(back.deadline, DateTime(2027, 1, 5));
    });
  });

  group('SavingsCategory', () {
    const dbValues = {
      SavingsCategory.vehicle: 'Vehicle',
      SavingsCategory.property: 'Property',
      SavingsCategory.education: 'Education',
      SavingsCategory.electronicGadget: 'Electronic Gadget',
      SavingsCategory.other: 'Other',
    };

    for (final category in SavingsCategory.values) {
      test('${category.name} round-trips and has a label', () {
        expect(category.toSupabase(), dbValues[category]);
        expect(
          SavingsCategoryMapper.fromSupabase(category.toSupabase()),
          category,
        );
        expect(category.label, dbValues[category]);
      });
    }
  });
}
