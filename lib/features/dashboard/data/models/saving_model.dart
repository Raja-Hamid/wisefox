import 'package:wisefox/core/utilities/parse.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';

class SavingModel extends SavingEntity {
  const SavingModel({
    super.id,
    required super.category,
    required super.description,
    required super.totalAmount,
    required super.savedAmount,
    required super.deadline,
  });

  /// Reads a `savings` row. Unknown categories read back as
  /// [SavingsCategory.other].
  factory SavingModel.fromSupabase({required Map<String, dynamic> savingData}) {
    return SavingModel(
      id: savingData['id'] as String?,
      category: SavingsCategoryMapper.fromSupabase(
        savingData['category'] as String?,
      ),
      description: savingData['description'] as String? ?? '',
      totalAmount: parseAmount(savingData['total_amount']),
      savedAmount: parseAmount(savingData['saved_amount']),
      deadline: parseRequiredDate(savingData['deadline']),
    );
  }

  factory SavingModel.fromEntity({required SavingEntity entity}) {
    return SavingModel(
      id: entity.id,
      category: entity.category,
      description: entity.description,
      totalAmount: entity.totalAmount,
      savedAmount: entity.savedAmount,
      deadline: entity.deadline,
    );
  }

  /// Columns written on insert. `saved_amount` is the opening balance;
  /// `id` and `user_id` are filled by the database.
  Map<String, dynamic> toInsertJson() => {
    'category': category.toSupabase(),
    'description': description,
    'total_amount': totalAmount,
    'saved_amount': savedAmount,
    'deadline': toDbDate(deadline),
  };

  /// Columns written on update. `saved_amount` is left out: it can only change
  /// through `add_saving_contribution`.
  Map<String, dynamic> toUpdateJson() => {
    'category': category.toSupabase(),
    'description': description,
    'total_amount': totalAmount,
    'deadline': toDbDate(deadline),
  };

  SavingEntity toEntity() {
    return SavingEntity(
      id: id,
      category: category,
      description: description,
      totalAmount: totalAmount,
      savedAmount: savedAmount,
      deadline: deadline,
    );
  }
}
