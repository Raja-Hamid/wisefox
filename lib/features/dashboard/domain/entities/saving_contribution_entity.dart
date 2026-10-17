import 'package:equatable/equatable.dart';

/// One deposit (positive [amount]) or withdrawal (negative [amount]) against a
/// savings goal. Contributions are append-only.
class SavingContributionEntity extends Equatable {
  final String? id;
  final String savingId;
  final double amount;
  final DateTime date;
  final String? note;

  const SavingContributionEntity({
    this.id,
    required this.savingId,
    required this.amount,
    required this.date,
    this.note,
  });

  bool get isWithdrawal => amount < 0;

  /// Returns a copy with the given fields replaced. [note] is wrapped in a
  /// function so it can be cleared: `copyWith(note: () => null)`.
  SavingContributionEntity copyWith({
    String? id,
    String? savingId,
    double? amount,
    DateTime? date,
    String? Function()? note,
  }) {
    return SavingContributionEntity(
      id: id ?? this.id,
      savingId: savingId ?? this.savingId,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      note: note != null ? note() : this.note,
    );
  }

  @override
  List<Object?> get props => [id, savingId, amount, date, note];
}
