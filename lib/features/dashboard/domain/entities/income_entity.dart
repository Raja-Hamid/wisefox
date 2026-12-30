import 'package:equatable/equatable.dart';

class IncomeEntity extends Equatable {
  /// Database id. `null` for an income that has not been saved yet.
  final String? id;
  final IncomeType type;
  final double amount;
  final String? description;
  final DateTime date;

  const IncomeEntity({
    this.id,
    required this.type,
    required this.amount,
    this.description,
    required this.date,
  });

  /// Returns a copy with the given fields replaced. [description] is wrapped in a
  /// function so it can be cleared: `copyWith(description: () => null)`.
  IncomeEntity copyWith({
    String? id,
    IncomeType? type,
    double? amount,
    String? Function()? description,
    DateTime? date,
  }) {
    return IncomeEntity(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      description: description != null ? description() : this.description,
      date: date ?? this.date,
    );
  }

  @override
  List<Object?> get props => [id, type, amount, description, date];
}

enum IncomeType { salary, business, freelance, pocketMoney, other }

extension IncomeTypeMapper on IncomeType {
  /// Text shown in the UI.
  String get label {
    switch (this) {
      case IncomeType.salary:
        return 'Salary';
      case IncomeType.business:
        return 'Business';
      case IncomeType.freelance:
        return 'Freelance';
      case IncomeType.pocketMoney:
        return 'Pocket Money';
      case IncomeType.other:
        return 'Other';
    }
  }

  /// Value stored in `incomes.type` (must match `incomes_type_check`).
  String toSupabase() {
    switch (this) {
      case IncomeType.salary:
        return "Salary";
      case IncomeType.business:
        return "Business";
      case IncomeType.freelance:
        return "Freelance";
      case IncomeType.pocketMoney:
        return "Pocket Money";
      case IncomeType.other:
        return "Other";
    }
  }

  /// Unknown or missing values read back as [IncomeType.other].
  static IncomeType fromSupabase(String? value) {
    switch (value) {
      case "Salary":
        return IncomeType.salary;
      case "Business":
        return IncomeType.business;
      case "Freelance":
        return IncomeType.freelance;
      case "Pocket Money":
        return IncomeType.pocketMoney;
      default:
        return IncomeType.other;
    }
  }
}
