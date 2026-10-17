import 'package:wisefox/core/utilities/parse.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

class SpendingModel extends SpendingEntity {
  const SpendingModel({
    super.id,
    required super.category,
    required super.amount,
    super.description,
    required super.date,
  });

  /// Reads a `spendings` row. Unknown categories read back as
  /// [SpendingCategory.other].
  factory SpendingModel.fromSupabase({
    required Map<String, dynamic> spendingData,
  }) {
    return SpendingModel(
      id: spendingData['id'] as String?,
      category: SpendingCategoryMapper.fromSupabase(
        spendingData['category'] as String?,
      ),
      amount: parseAmount(spendingData['amount']),
      description: spendingData['description'] as String?,
      date: parseRequiredDate(spendingData['date']),
    );
  }

  factory SpendingModel.fromEntity({required SpendingEntity entity}) {
    return SpendingModel(
      id: entity.id,
      category: entity.category,
      amount: entity.amount,
      description: entity.description,
      date: entity.date,
    );
  }

  /// Columns written on insert. `id` and `user_id` are filled by the database.
  Map<String, dynamic> toInsertJson() => {
    'category': category.toSupabase(),
    'amount': amount,
    'description': description,
    'date': toDbTimestamp(date),
  };

  /// Columns written on update.
  Map<String, dynamic> toUpdateJson() => toInsertJson();

  SpendingEntity toEntity() {
    return SpendingEntity(
      id: id,
      category: category,
      amount: amount,
      description: description,
      date: date,
    );
  }
}
