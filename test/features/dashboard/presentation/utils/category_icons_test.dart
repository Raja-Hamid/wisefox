import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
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

  test('glyph fallbacks where no SVG fits', () {
    expect(SavingsCategory.education.categoryIcon.icon, CupertinoIcons.book);
    expect(IncomeType.pocketMoney.categoryIcon.isAsset, isFalse);
    expect(
      SavingsCategory.vehicle.categoryIcon.asset,
      'assets/icons/Car-Icon.svg',
    );
  });
}
