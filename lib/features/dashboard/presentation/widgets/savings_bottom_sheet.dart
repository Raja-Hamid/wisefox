import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_sheet.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/utils/decimal_amount_formatter.dart';

/// The bare symbol for [currency] (`Rs.`, `$`, `€`), or the code itself when
/// it has no symbol. Used in field labels such as "Total amount (Rs.)".
String currencySymbolOf(String? currency) {
  final code = (currency ?? 'PKR').toUpperCase();
  return (currencySymbols[code] ?? code).trim();
}

/// Today as a calendar date (local midnight).
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Shows a date-only [CupertinoDatePicker] in a bottom popup with a Done
/// button. [initial] is reported through [onChanged] before the picker opens,
/// because the picker itself only reports changes (so "Done" without
/// scrolling still keeps the date it showed).
Future<void> showSheetDatePicker(
  BuildContext context, {
  required DateTime initial,
  required DateTime minimumDate,
  required DateTime maximumDate,
  required ValueChanged<DateTime> onChanged,
}) async {
  var start = initial;
  if (start.isBefore(minimumDate)) start = minimumDate;
  if (start.isAfter(maximumDate)) start = maximumDate;
  onChanged(start);
  await showCupertinoModalPopup<void>(
    context: context,
    builder: (context) {
      return Container(
        height: 280 + MediaQuery.paddingOf(context).bottom,
        decoration: BoxDecoration(
          color: AppColors.snow,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.only(top: 6.h, right: 10.w),
                  child: CupertinoButton(
                    key: const ValueKey('date-picker-done'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Done',
                      style: TextStyle(
                        color: AppColors.link,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.date,
                  initialDateTime: start,
                  minimumDate: minimumDate,
                  maximumDate: maximumDate,
                  onDateTimeChanged: (value) => onChanged(dateOnly(value)),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The add / edit form for a savings goal. It closes with the goal (a
/// [SavingEntity]); the caller sends Add or Update.
///
/// In edit mode ([initial] set) the saved amount is shown read-only: it only
/// changes through contributions. The returned entity keeps [initial]'s id and
/// saved amount.
class SavingsBottomSheet extends StatefulWidget {
  /// The goal to edit; `null` to add a new one.
  final SavingEntity? initial;

  /// ISO code used for the amount labels.
  final String currency;

  /// Fixes "today" in tests.
  final DateTime Function()? clock;

  const SavingsBottomSheet({
    super.key,
    this.initial,
    this.currency = 'PKR',
    this.clock,
  });

  bool get isEditing => initial != null;

  /// The default deadline for a new goal: six months after [today].
  static DateTime defaultDeadline(DateTime today) =>
      DateTime(today.year, today.month + 6, today.day);

  /// Opens the sheet in a modal popup and resolves to the saved goal, or
  /// `null` when dismissed.
  static Future<SavingEntity?> show(
    BuildContext context, {
    SavingEntity? initial,
    String currency = 'PKR',
  }) {
    return showAuroraSheet<SavingEntity>(
      context,
      SavingsBottomSheet(initial: initial, currency: currency),
    );
  }

  @override
  State<SavingsBottomSheet> createState() => _SavingsBottomSheetState();
}

class _SavingsBottomSheetState extends State<SavingsBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _categoryKey = GlobalKey();
  final _descriptionController = TextEditingController();
  final _totalAmountController = TextEditingController();
  final _savedAmountController = TextEditingController();
  final _deadlineController = TextEditingController();
  SavingsCategory? _selectedCategory;
  bool _showCategoryError = false;

  /// Set by the first failed save; fields then re-validate as they change.
  bool _submitted = false;

  /// Picked deadline as a calendar date (local midnight).
  late DateTime _deadline;

  /// The deadline the goal had when the sheet opened (edit mode), which may be
  /// past for an overdue goal; keeping it unchanged is allowed.
  DateTime? _originalDeadline;

  DateTime get _today => dateOnly((widget.clock ?? DateTime.now)());

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _selectedCategory = initial.category;
      _descriptionController.text = initial.description;
      _totalAmountController.text = _plain(initial.totalAmount);
      _savedAmountController.text = plainAmount(initial.savedAmount);
      _originalDeadline = dateOnly(initial.deadline);
      _setDeadline(initial.deadline);
    } else {
      _setDeadline(SavingsBottomSheet.defaultDeadline(_today));
    }
  }

  /// An amount as editable text: `1500`, `1500.5`.
  static String _plain(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
  }

  void _setDeadline(DateTime value) {
    _deadline = dateOnly(value);
    _deadlineController.text = shortDate(_deadline);
  }

  String? _validateDeadline() {
    if (_originalDeadline != null && _deadline == _originalDeadline) {
      return null;
    }
    if (!_deadline.isAfter(_today)) return 'Deadline must be in the future';
    return null;
  }

  String? _validateTotal(String? value) {
    final error = Validators.validateAmount(value);
    if (error != null) return error;
    final initial = widget.initial;
    if (initial != null && double.parse(value!.trim()) < initial.savedAmount) {
      return 'Total cannot be less than the '
          '${formatMoney(initial.savedAmount, currency: widget.currency)} '
          'already saved';
    }
    return null;
  }

  String? _validateSaved(String? value) {
    // Optional: an empty field means nothing saved yet.
    if ((value ?? '').trim().isEmpty) return null;
    return Validators.validateSavedAmount(value, _totalAmountController.text);
  }

  Future<void> _pickDeadline() async {
    final today = _today;
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    await showSheetDatePicker(
      context,
      initial: _deadline,
      minimumDate: tomorrow,
      maximumDate: DateTime(2100, 12, 31),
      onChanged: (value) {
        if (mounted) setState(() => _setDeadline(value));
      },
    );
    _formKey.currentState?.validate();
  }

  void _save() {
    final invalid = _formKey.currentState!.validateGranularly();
    final formValid = invalid.isEmpty;
    setState(() {
      _showCategoryError = _selectedCategory == null;
      if (!formValid || _selectedCategory == null) _submitted = true;
    });
    if (!formValid || _selectedCategory == null) {
      _showFirstError(invalid);
      return;
    }

    final description = _descriptionController.text.trim();
    final total = double.parse(_totalAmountController.text.trim());
    final initial = widget.initial;
    final SavingEntity result;
    if (initial != null) {
      result = initial.copyWith(
        category: _selectedCategory,
        description: description,
        totalAmount: total,
        deadline: _deadline,
      );
    } else {
      final savedText = _savedAmountController.text.trim();
      result = SavingEntity(
        category: _selectedCategory!,
        description: description,
        totalAmount: total,
        savedAmount: savedText.isEmpty ? 0 : double.parse(savedText),
        deadline: _deadline,
      );
    }
    Navigator.of(context).pop(result);
  }

  /// Scrolls to the topmost error; small screens can hide it.
  void _showFirstError(Set<FormFieldState<Object?>> invalid) {
    double top(BuildContext context) =>
        (context.findRenderObject()! as RenderBox)
            .localToGlobal(Offset.zero)
            .dy;
    final contexts = [
      if (_selectedCategory == null) _categoryKey.currentContext!,
      for (final field in invalid) field.context,
    ]..sort((a, b) => top(a).compareTo(top(b)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!contexts.first.mounted) return;
      Scrollable.ensureVisible(
        contexts.first,
        duration: const Duration(milliseconds: 200),
      );
    });
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _totalAmountController.dispose();
    _savedAmountController.dispose();
    _deadlineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final symbol = currencySymbolOf(widget.currency);
    return Form(
      key: _formKey,
      autovalidateMode:
          _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
      child: AuroraSheet(
        title: widget.isEditing ? 'Edit goal' : 'New goal',
        scrollKey: const ValueKey('savings-sheet-scroll'),
        footer: AuroraButton(
          key: const ValueKey('savings-sheet-save'),
          label: 'Save goal',
          onPressed: _save,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 8.h),
            KeyedSubtree(key: _categoryKey, child: _categories()),
            if (_showCategoryError)
              Padding(
                padding: EdgeInsets.only(top: 10.h),
                child: Center(
                  child: Text(
                    'Please choose a category',
                    key: const ValueKey('savings-category-error'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.danger, fontSize: 13.sp),
                  ),
                ),
              ),
            SizedBox(height: 22.h),
            CustomTextField(
              title: 'Description',
              hintedText: 'What are you saving for?',
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              controller: _descriptionController,
              validator: Validators.validateDescription,
            ),
            SizedBox(height: 18.h),
            CustomTextField(
              title: 'Total amount ($symbol)',
              hintedText: '0',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: const [DecimalAmountFormatter()],
              textInputAction: TextInputAction.next,
              controller: _totalAmountController,
              validator: _validateTotal,
            ),
            SizedBox(height: 18.h),
            if (widget.isEditing) ...[
              CustomTextField(
                title: 'Saved amount ($symbol)',
                hintedText: '',
                controller: _savedAmountController,
                readOnly: true,
              ),
              Padding(
                padding: EdgeInsets.only(top: 6.h, left: 12.w),
                child: Text(
                  'Use Add money or Withdraw to change it.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.sp),
                ),
              ),
            ] else
              CustomTextField(
                title: 'Saved amount ($symbol)',
                hintedText: '0',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [DecimalAmountFormatter()],
                controller: _savedAmountController,
                validator: _validateSaved,
              ),
            SizedBox(height: 18.h),
            CustomTextField(
              key: const ValueKey('savings-deadline-field'),
              title: 'Deadline',
              hintedText: 'Choose a date',
              controller: _deadlineController,
              icon: CupertinoIcons.calendar,
              onIconTap: _pickDeadline,
              readOnly: true,
              validator: (_) => _validateDeadline(),
              onTap: _pickDeadline,
            ),
          ],
        ),
      ),
    );
  }

  /// Five round choices in a row, or fewer when large text needs the width.
  Widget _categories() {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final perRow =
        scale <= 1.15
            ? 5
            : scale <= 1.8
            ? 3
            : 2;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth / perRow).floorToDouble();
        return SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.center,
            runSpacing: 10.h,
            children: [
              for (final category in SavingsCategory.values)
                SizedBox(
                  width: width,
                  child: _CategoryChoice(
                    key: ValueKey('savings-category-${category.name}'),
                    category: category,
                    selected: _selectedCategory == category,
                    onTap:
                        () => setState(() {
                          _selectedCategory = category;
                          _showCategoryError = false;
                        }),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// A round category button: tinted, or solid indigo when [selected].
class _CategoryChoice extends StatelessWidget {
  final SavingsCategory category;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChoice({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: category.label,
      // The child's semantics are excluded, so the tap is declared here.
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 2.w),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 52.r,
                height: 52.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.indigo : category.tint.background,
                  shape: BoxShape.circle,
                ),
                child: category.categoryIcon.build(
                  size: 24.r,
                  color:
                      selected
                          ? CupertinoColors.white
                          : category.tint.foreground,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                // "Electronic Gadget" does not fit under the circle.
                category == SavingsCategory.electronicGadget
                    ? 'Gadget'
                    : category.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.ink : AppColors.muted,
                  fontSize: 12.sp,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
