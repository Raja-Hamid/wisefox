import 'package:wisefox/core/utilities/parse.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_contribution_entity.dart';

class SavingContributionModel extends SavingContributionEntity {
  const SavingContributionModel({
    super.id,
    required super.savingId,
    required super.amount,
    required super.date,
    super.note,
  });

  /// Reads a `saving_contributions` row.
  factory SavingContributionModel.fromSupabase({
    required Map<String, dynamic> contributionData,
  }) {
    return SavingContributionModel(
      id: contributionData['id'] as String?,
      savingId: contributionData['saving_id'] as String,
      amount: parseAmount(contributionData['amount']),
      date: parseRequiredDate(contributionData['date']),
      note: contributionData['note'] as String?,
    );
  }

  factory SavingContributionModel.fromEntity({
    required SavingContributionEntity entity,
  }) {
    return SavingContributionModel(
      id: entity.id,
      savingId: entity.savingId,
      amount: entity.amount,
      date: entity.date,
      note: entity.note,
    );
  }

  /// Parameters for the `add_saving_contribution` RPC.
  Map<String, dynamic> toRpcParams() => {
    'p_saving_id': savingId,
    'p_amount': amount,
    'p_date': toDbTimestamp(date),
    'p_note': note,
  };

  SavingContributionEntity toEntity() {
    return SavingContributionEntity(
      id: id,
      savingId: savingId,
      amount: amount,
      date: date,
      note: note,
    );
  }
}
