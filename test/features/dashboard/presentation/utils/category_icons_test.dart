import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';

void main() {
  final icons = <CategoryIcon>[
    ...IncomeType.values.map((e) => e.categoryIcon),
    ...SpendingCategory.values.map((e) => e.categoryIcon),
    ...SavingsCategory.values.map((e) => e.categoryIcon),
  ];

  test('every category has an icon whose asset exists', () {
    for (final icon in icons) {
      expect((icon.asset == null) != (icon.icon == null), isTrue);
      if (icon.asset != null) {
        expect(File(icon.asset!).existsSync(), isTrue, reason: icon.asset);
      }
    }
  });

  test('every category has its own tint colours', () {
    // Slices and legends of one chart must be told apart.
    expect({
      for (final c in SpendingCategory.values) c.tint.chart,
    }, hasLength(SpendingCategory.values.length));
    expect({
      for (final t in IncomeType.values) t.tint.chart,
    }, hasLength(IncomeType.values.length));
  });

  test('picks the matching icon', () {
    expect(
      SavingsCategory.education.categoryIcon.asset,
      'assets/icons/Book.svg',
    );
    expect(IncomeType.pocketMoney.categoryIcon.asset, 'assets/icons/Gift.svg');
    expect(
      SavingsCategory.vehicle.categoryIcon.asset,
      'assets/icons/Car-Icon.svg',
    );
  });
}
