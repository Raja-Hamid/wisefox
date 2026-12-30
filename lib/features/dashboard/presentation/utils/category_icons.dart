import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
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
        return const CategoryIcon.glyph(CupertinoIcons.money_dollar);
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
        return const CategoryIcon.asset(AppAssets.emptyWallet);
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
        return const CategoryIcon.glyph(CupertinoIcons.book);
      case SavingsCategory.electronicGadget:
        return const CategoryIcon.glyph(CupertinoIcons.device_phone_portrait);
      case SavingsCategory.other:
        return const CategoryIcon.asset(AppAssets.savings);
    }
  }
}
