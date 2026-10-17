import 'package:equatable/equatable.dart';

class SpendingEntity extends Equatable {
  /// Database id. `null` for a spending that has not been saved yet.
  final String? id;
  final SpendingCategory category;
  final double amount;
  final String? description;
  final DateTime date;

  const SpendingEntity({
    this.id,
    required this.category,
    required this.amount,
    this.description,
    required this.date,
  });

  /// Returns a copy with the given fields replaced. [description] is wrapped in a
  /// function so it can be cleared: `copyWith(description: () => null)`.
  SpendingEntity copyWith({
    String? id,
    SpendingCategory? category,
    double? amount,
    String? Function()? description,
    DateTime? date,
  }) {
    return SpendingEntity(
      id: id ?? this.id,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      description: description != null ? description() : this.description,
      date: date ?? this.date,
    );
  }

  @override
  List<Object?> get props => [id, category, amount, description, date];
}

enum SpendingCategory { food, transportation, entertainment, shopping, other }

extension SpendingCategoryMapper on SpendingCategory {
  /// Text shown in the UI.
  String get label {
    switch (this) {
      case SpendingCategory.food:
        return 'Food';
      case SpendingCategory.transportation:
        return 'Transportation';
      case SpendingCategory.entertainment:
        return 'Entertainment';
      case SpendingCategory.shopping:
        return 'Shopping';
      case SpendingCategory.other:
        return 'Other';
    }
  }

  /// Value stored in `spendings.category` (must match
  /// `spendings_category_check`).
  String toSupabase() {
    switch (this) {
      case SpendingCategory.food:
        return "Food";
      case SpendingCategory.transportation:
        return "Transportation";
      case SpendingCategory.entertainment:
        return "Entertainment";
      case SpendingCategory.shopping:
        return "Shopping";
      case SpendingCategory.other:
        return "Other";
    }
  }

  /// Unknown or missing values read back as [SpendingCategory.other].
  static SpendingCategory fromSupabase(String? value) {
    switch (value) {
      case "Food":
        return SpendingCategory.food;
      case "Transportation":
        return SpendingCategory.transportation;
      case "Entertainment":
        return SpendingCategory.entertainment;
      case "Shopping":
        return SpendingCategory.shopping;
      default:
        return SpendingCategory.other;
    }
  }
}
