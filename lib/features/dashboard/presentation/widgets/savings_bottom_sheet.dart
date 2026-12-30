import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/utils/decimal_amount_formatter.dart';

/// The bare symbol for [currency] (`Rs.`, `$`, `€`), or the code itself when
/// it has no symbol. Used in field labels such as "Total Amount (Rs.)".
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
        height: 250.h,
        color: CupertinoColors.systemBackground.resolveFrom(context),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: CupertinoButton(
                key: const ValueKey('date-picker-done'),
                child: const Text('Done'),
                onPressed: () => Navigator.of(context).pop(),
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
    return showCupertinoModalPopup<SavingEntity>(
      context: context,
      builder:
          (context) => CupertinoPopupSurface(
            isSurfacePainted: true,
            child: SavingsBottomSheet(initial: initial, currency: currency),
          ),
    );
  }

  @override
  State<SavingsBottomSheet> createState() => _SavingsBottomSheetState();
}

class _SavingsBottomSheetState extends State<SavingsBottomSheet> {
  final _formKey = GlobalKey<FormState>();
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
      _savedAmountController.text = formatMoney(
        initial.savedAmount,
        currency: widget.currency,
      );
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
    final tomorrow = _today.add(const Duration(days: 1));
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
    final formValid = _formKey.currentState!.validate();
    setState(() {
      _showCategoryError = _selectedCategory == null;
      if (!formValid || _selectedCategory == null) _submitted = true;
    });
    if (!formValid || _selectedCategory == null) return;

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
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.85,
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20.r, 20.r, 20.r, 20.r + keyboard),
      decoration: const BoxDecoration(color: AppColors.eggWhite),
      child: Form(
        key: _formKey,
        autovalidateMode:
            _submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 50.w,
                height: 5.h,
                decoration: BoxDecoration(
                  color: AppColors.darkGrey,
                  borderRadius: BorderRadius.circular(5.r),
                ),
              ),
            ),
            SizedBox(height: 20.h),
            Text(
              widget.isEditing ? 'Edit Saving' : 'Add Saving',
              style: TextStyle(
                color: AppColors.black,
                fontSize: 24.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 10.h),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('savings-sheet-scroll'),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 20.h),
                    Text(
                      'Category',
                      style: TextStyle(
                        color: AppColors.lightBlack,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 20.h),
                    _categoryChips(),
                    if (_showCategoryError) ...[
                      SizedBox(height: 8.h),
                      Text(
                        'Please select a category',
                        key: const ValueKey('savings-category-error'),
                        style: TextStyle(
                          color: CupertinoColors.systemRed,
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                    SizedBox(height: 30.h),
                    CustomTextField(
                      title: 'Description',
                      hintedText: 'Enter Description',
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.next,
                      controller: _descriptionController,
                      validator: Validators.validateDescription,
                    ),
                    SizedBox(height: 20.h),
                    CustomTextField(
                      title: 'Total Amount ($symbol)',
                      hintedText: 'Enter Amount',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [DecimalAmountFormatter()],
                      textInputAction: TextInputAction.next,
                      controller: _totalAmountController,
                      validator: _validateTotal,
                    ),
                    SizedBox(height: 20.h),
                    if (widget.isEditing) ...[
                      CustomTextField(
                        title: 'Saved Amount ($symbol)',
                        hintedText: '',
                        controller: _savedAmountController,
                        readOnly: true,
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        'Use Add money or Withdraw to change it.',
                        style: TextStyle(
                          color: AppColors.darkGrey,
                          fontSize: 12.sp,
                        ),
                      ),
                    ] else
                      CustomTextField(
                        title: 'Saved Amount ($symbol)',
                        hintedText: '0',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [DecimalAmountFormatter()],
                        controller: _savedAmountController,
                        validator: _validateSaved,
                      ),
                    SizedBox(height: 20.h),
                    CustomTextField(
                      key: const ValueKey('savings-deadline-field'),
                      title: 'Deadline',
                      hintedText: 'Select a date',
                      controller: _deadlineController,
                      readOnly: true,
                      validator: (_) => _validateDeadline(),
                      onTap: _pickDeadline,
                    ),
                    SizedBox(height: 30.h),
                  ],
                ),
              ),
            ),
            SizedBox(height: 10.h),
            CupertinoButton(
              key: const ValueKey('savings-sheet-save'),
              sizeStyle: CupertinoButtonSize.large,
              minimumSize: Size(double.infinity, 10.h),
              borderRadius: BorderRadius.circular(25.r),
              color: AppColors.purple,
              onPressed: _save,
              child: Text(
                'Save',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryChips() {
    return SizedBox(
      // Never under the 44 px tap target plus the border, on short screens.
      height: math.max(50.h, kMinInteractiveDimensionCupertino + 4),
      child: ListView.builder(
        itemCount: SavingsCategory.values.length,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemBuilder: (context, index) {
          final category = SavingsCategory.values[index];
          final isSelected = _selectedCategory == category;
          final borderColor =
              isSelected
                  ? AppColors.purple
                  : _showCategoryError
                  ? CupertinoColors.systemRed.withValues(alpha: 0.6)
                  : AppColors.black;
          return Container(
            margin: EdgeInsets.only(right: 15.w),
            decoration: BoxDecoration(
              color:
                  isSelected
                      ? AppColors.purple.withValues(alpha: 0.2)
                      : CupertinoColors.transparent,
              border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
              borderRadius: BorderRadius.circular(25.r),
            ),
            child: Semantics(
              selected: isSelected,
              button: true,
              child: CupertinoButton(
                key: ValueKey('savings-category-${category.name}'),
                onPressed:
                    () => setState(() {
                      _selectedCategory = category;
                      _showCategoryError = false;
                    }),
                child: Text(
                  category.label,
                  style: TextStyle(
                    color: AppColors.black,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
