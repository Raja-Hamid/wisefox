import 'package:equatable/equatable.dart';

class SavingEntity extends Equatable {
  /// Database id. `null` for a goal that has not been saved yet.
  final String? id;
  final SavingsCategory category;
  final String description;
  final double totalAmount;

  /// Opening balance on insert. Afterwards it changes only through
  /// contributions (`add_saving_contribution`).
  final double savedAmount;

  /// Target day (a calendar date, local midnight).
  final DateTime deadline;

  const SavingEntity({
    this.id,
    required this.category,
    required this.description,
    required this.totalAmount,
    required this.savedAmount,
    required this.deadline,
  });

  SavingEntity copyWith({
    String? id,
    SavingsCategory? category,
    String? description,
    double? totalAmount,
    double? savedAmount,
    DateTime? deadline,
  }) {
    return SavingEntity(
      id: id ?? this.id,
      category: category ?? this.category,
      description: description ?? this.description,
      totalAmount: totalAmount ?? this.totalAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      deadline: deadline ?? this.deadline,
    );
  }

  @override
  List<Object?> get props => [
    id,
    category,
    description,
    totalAmount,
    savedAmount,
    deadline,
  ];
}

enum SavingsCategory { vehicle, property, education, electronicGadget, other }

extension SavingsCategoryMapper on SavingsCategory {
  /// Text shown in the UI.
  String get label {
    switch (this) {
      case SavingsCategory.vehicle:
        return 'Vehicle';
      case SavingsCategory.property:
        return 'Property';
      case SavingsCategory.education:
        return 'Education';
      case SavingsCategory.electronicGadget:
        return 'Electronic Gadget';
      case SavingsCategory.other:
        return 'Other';
    }
  }

  /// Value stored in `savings.category` (must match `savings_category_check`).
  String toSupabase() {
    switch (this) {
      case SavingsCategory.vehicle:
        return "Vehicle";
      case SavingsCategory.property:
        return "Property";
      case SavingsCategory.education:
        return "Education";
      case SavingsCategory.electronicGadget:
        return "Electronic Gadget";
      case SavingsCategory.other:
        return "Other";
    }
  }

  /// Unknown or missing values read back as [SavingsCategory.other].
  static SavingsCategory fromSupabase(String? value) {
    switch (value) {
      case "Vehicle":
        return SavingsCategory.vehicle;
      case "Property":
        return SavingsCategory.property;
      case "Education":
        return SavingsCategory.education;
      case "Electronic Gadget":
        return SavingsCategory.electronicGadget;
      default:
        return SavingsCategory.other;
    }
  }
}
