import 'package:wisefox/core/utilities/parse.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';

class IncomeModel extends IncomeEntity {
  const IncomeModel({
    super.id,
    required super.type,
    required super.amount,
    super.description,
    required super.date,
  });

  /// Reads an `incomes` row. Unknown types read back as [IncomeType.other].
  factory IncomeModel.fromSupabase({required Map<String, dynamic> incomeData}) {
    return IncomeModel(
      id: incomeData['id'] as String?,
      type: IncomeTypeMapper.fromSupabase(incomeData['type'] as String?),
      amount: parseAmount(incomeData['amount']),
      description: incomeData['description'] as String?,
      date: parseRequiredDate(incomeData['date']),
    );
  }

  factory IncomeModel.fromEntity({required IncomeEntity entity}) {
    return IncomeModel(
      id: entity.id,
      type: entity.type,
      amount: entity.amount,
      description: entity.description,
      date: entity.date,
    );
  }

  /// Columns written on insert. `id` and `user_id` are filled by the database.
  Map<String, dynamic> toInsertJson() => {
    'type': type.toSupabase(),
    'amount': amount,
    'description': description,
    'date': toDbTimestamp(date),
  };

  /// Columns written on update.
  Map<String, dynamic> toUpdateJson() => toInsertJson();

  IncomeEntity toEntity() {
    return IncomeEntity(
      id: id,
      type: type,
      amount: amount,
      description: description,
      date: date,
    );
  }
}
