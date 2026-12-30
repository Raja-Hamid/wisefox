import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

/// The icon for a category: an SVG from [AppAssets], or a [CupertinoIcons]
/// glyph where no bundled SVG fits. Exactly one of [asset] / [icon] is set.
class CategoryIcon {
  final String? asset;
  final IconData? icon;

  const CategoryIcon.asset(String this.asset) : icon = null;
  const CategoryIcon.glyph(IconData this.icon) : asset = null;

  bool get isAsset => asset != null;

  /// Renders the icon at [size]. [color], when given, tints both kinds.
  Widget build({required double size, Color? color}) {
    if (asset != null) {
      return SvgPicture.asset(
        asset!,
        width: size,
        height: size,
        colorFilter:
            color == null ? null : ColorFilter.mode(color, BlendMode.srcIn),
      );
    }
    return Icon(icon, size: size, color: color);
  }

  @override
  bool operator ==(Object other) =>
      other is CategoryIcon && other.asset == asset && other.icon == icon;

  @override
  int get hashCode => Object.hash(asset, icon);
}

extension IncomeTypeIcon on IncomeType {
  CategoryIcon get categoryIcon {
    switch (this) {
      case IncomeType.salary:
        return const CategoryIcon.asset(AppAssets.salary);
      case IncomeType.business:
        return const CategoryIcon.asset(AppAssets.business);
      case IncomeType.freelance:
        return const CategoryIcon.asset(AppAssets.freelance);
      case IncomeType.pocketMoney:
        return const CategoryIcon.asset(AppAssets.gift);
      case IncomeType.other:
        return const CategoryIcon.asset(AppAssets.dollarCircle);
    }
  }
}

extension SpendingCategoryIcon on SpendingCategory {
  CategoryIcon get categoryIcon {
    switch (this) {
      case SpendingCategory.food:
        return const CategoryIcon.asset(AppAssets.food);
      case SpendingCategory.transportation:
        return const CategoryIcon.asset(AppAssets.transport);
      case SpendingCategory.entertainment:
        return const CategoryIcon.asset(AppAssets.entertainment);
      case SpendingCategory.shopping:
        return const CategoryIcon.asset(AppAssets.shopping);
      case SpendingCategory.other:
        return const CategoryIcon.asset(AppAssets.receipt);
    }
  }
}

extension SavingsCategoryIcon on SavingsCategory {
  CategoryIcon get categoryIcon {
    switch (this) {
      case SavingsCategory.vehicle:
        return const CategoryIcon.asset(AppAssets.car);
      case SavingsCategory.property:
        return const CategoryIcon.asset(AppAssets.property);
      case SavingsCategory.education:
        return const CategoryIcon.asset(AppAssets.book);
      case SavingsCategory.electronicGadget:
        return const CategoryIcon.asset(AppAssets.laptop);
      case SavingsCategory.other:
        return const CategoryIcon.asset(AppAssets.flag);
    }
  }
}

/// A category's colours: the pale [background] circle, the [foreground] icon
/// on it, and the solid [chart] colour for slices and legends.
class CategoryTint {
  final Color background;
  final Color foreground;
  final Color chart;

  const CategoryTint(this.background, this.foreground, this.chart);

  static const lilac = CategoryTint(
    AppColors.tintLilac,
    AppColors.onTintLilac,
    AppColors.chartLilac,
  );
  static const blue = CategoryTint(
    AppColors.tintBlue,
    AppColors.onTintBlue,
    AppColors.chartBlue,
  );
  static const indigo = CategoryTint(
    AppColors.tintIndigo,
    AppColors.indigo,
    AppColors.indigo,
  );
  static const green = CategoryTint(
    AppColors.tintGreen,
    AppColors.incomeText,
    AppColors.chartGreen,
  );
  static const grey = CategoryTint(
    AppColors.tintGrey,
    AppColors.onTintGrey,
    AppColors.chartGrey,
  );
}

extension IncomeTypeTint on IncomeType {
  CategoryTint get tint => switch (this) {
    IncomeType.salary => CategoryTint.green,
    IncomeType.business => CategoryTint.blue,
    IncomeType.freelance => CategoryTint.lilac,
    IncomeType.pocketMoney => CategoryTint.indigo,
    IncomeType.other => CategoryTint.grey,
  };
}

extension SpendingCategoryTint on SpendingCategory {
  CategoryTint get tint => switch (this) {
    SpendingCategory.food => CategoryTint.lilac,
    SpendingCategory.transportation => CategoryTint.blue,
    SpendingCategory.entertainment => CategoryTint.green,
    SpendingCategory.shopping => CategoryTint.indigo,
    SpendingCategory.other => CategoryTint.grey,
  };
}

extension SavingsCategoryTint on SavingsCategory {
  CategoryTint get tint => switch (this) {
    SavingsCategory.vehicle => CategoryTint.blue,
    SavingsCategory.property => CategoryTint.green,
    SavingsCategory.education => CategoryTint.lilac,
    SavingsCategory.electronicGadget => CategoryTint.indigo,
    SavingsCategory.other => CategoryTint.grey,
  };
}
