import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/utils/decimal_amount_formatter.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transactions_segment.dart';

export 'package:wisefox/features/dashboard/presentation/utils/decimal_amount_formatter.dart'
    show DecimalAmountFormatter;

/// The form for adding or editing an income or a spending, shown in a
/// bottom sheet.
///
/// It never talks to the bloc: Save closes the sheet with the entry
/// (`Navigator.pop(context, entity)`), an [IncomeEntity] or a
/// [SpendingEntity], and the screen that opened it sends Add or Update.
/// In edit mode the returned entity keeps the [initial] entry's `id`.
class TransactionFormSheet extends StatefulWidget {
  final TransactionKind kind;
  final IncomeEntity? initialIncome;
  final SpendingEntity? initialSpending;

  /// ISO code used for the amount label, e.g. `PKR` → "Amount (Rs.)".
  final String currency;

  /// Source of "now": the default date and the latest date allowed.
  final DateTime Function()? clock;

  const TransactionFormSheet.income({
    super.key,
    IncomeEntity? initial,
    this.currency = 'PKR',
    this.clock,
  }) : kind = TransactionKind.income,
       initialIncome = initial,
       initialSpending = null;

  const TransactionFormSheet.spending({
    super.key,
    SpendingEntity? initial,
    this.currency = 'PKR',
    this.clock,
  }) : kind = TransactionKind.spending,
       initialSpending = initial,
       initialIncome = null;

  bool get isEditing => initialIncome != null || initialSpending != null;

  /// Opens the income form; resolves to the entry, or `null` when dismissed.
  static Future<IncomeEntity?> showIncome(
    BuildContext context, {
    IncomeEntity? initial,
    String currency = 'PKR',
    DateTime Function()? clock,
  }) => _show<IncomeEntity>(
    context,
    TransactionFormSheet.income(
      initial: initial,
      currency: currency,
      clock: clock,
    ),
  );

  /// Opens the spending form; resolves to the entry, or `null` when
  /// dismissed.
  static Future<SpendingEntity?> showSpending(
    BuildContext context, {
    SpendingEntity? initial,
    String currency = 'PKR',
    DateTime Function()? clock,
  }) => _show<SpendingEntity>(
    context,
    TransactionFormSheet.spending(
      initial: initial,
      currency: currency,
      clock: clock,
    ),
  );

  static Future<T?> _show<T>(BuildContext context, Widget sheet) =>
      showCupertinoModalPopup<T>(
        context: context,
        builder:
            (context) =>
                CupertinoPopupSurface(isSurfacePainted: true, child: sheet),
      );

  /// The amount as an editable string: `1500`, `12.5`, `12.05`.
  static String amountText(double amount) {
    if (amount == amount.truncateToDouble()) return amount.toStringAsFixed(0);
    var s = amount.toStringAsFixed(2);
    if (s.endsWith('0')) s = s.substring(0, s.length - 1);
    return s;
  }

  static const String categoryRequired = 'Please choose a category';
  static const String futureDate = "The date can't be in the future";

  @override
  State<TransactionFormSheet> createState() => _TransactionFormSheetState();
}

class _TransactionFormSheetState extends State<TransactionFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _dateController;

  IncomeType? _incomeType;
  SpendingCategory? _spendingCategory;
  late DateTime _date;
  bool _showCategoryError = false;

  /// Set by the first failed Save: from then on fields re-validate as they
  /// change, so a corrected value clears its error at once.
  bool _submitted = false;

  bool get _isIncome => widget.kind == TransactionKind.income;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  Color get _accent => _isIncome ? AppColors.mediumGreen : AppColors.purple;

  bool get _hasCategory =>
      _isIncome ? _incomeType != null : _spendingCategory != null;

  @override
  void initState() {
    super.initState();
    final income = widget.initialIncome;
    final spending = widget.initialSpending;
    _incomeType = income?.type;
    _spendingCategory = spending?.category;
    final amount = income?.amount ?? spending?.amount;
    _amountController = TextEditingController(
      text: amount == null ? '' : TransactionFormSheet.amountText(amount),
    );
    _descriptionController = TextEditingController(
      text: income?.description ?? spending?.description ?? '',
    );
    _date = (income?.date ?? spending?.date ?? _now()).toLocal();
    _dateController = TextEditingController(text: shortDate(_date));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  String get _currencyLabel {
    final symbol = (currencySymbols[widget.currency] ?? widget.currency).trim();
    return symbol.isEmpty ? widget.currency : symbol;
  }

  void _setDate(DateTime picked) {
    // Keep the original time of day, so entries on one day stay in order.
    var date = DateTime(
      picked.year,
      picked.month,
      picked.day,
      _date.hour,
      _date.minute,
      _date.second,
    );
    final now = _now();
    if (date.isAfter(now)) date = now;
    setState(() {
      _date = date;
      _dateController.text = shortDate(date);
    });
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = _now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    var picked = _date.isAfter(now) ? now : _date;
    await showCupertinoModalPopup<void>(
      context: context,
      builder:
          (context) => Container(
            height: 300.h,
            color: AppColors.white,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: CupertinoButton(
                      key: const ValueKey('transaction-date-done'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Done'),
                    ),
                  ),
                  Expanded(
                    child: CupertinoDatePicker(
                      mode: CupertinoDatePickerMode.date,
                      initialDateTime: picked,
                      maximumDate: endOfToday,
                      onDateTimeChanged: (value) => picked = value,
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
    if (mounted) _setDate(picked);
  }

  void _save() {
    final fieldsValid = _formKey.currentState!.validate();
    setState(() {
      _showCategoryError = !_hasCategory;
      if (!fieldsValid || !_hasCategory) _submitted = true;
    });
    if (!fieldsValid || !_hasCategory) return;

    final amount = double.parse(_amountController.text.trim());
    final description = _descriptionController.text.trim();
    final Object result;
    if (_isIncome) {
      final initial = widget.initialIncome;
      final text = description.isEmpty ? null : description;
      result =
          initial == null
              ? IncomeEntity(
                type: _incomeType!,
                amount: amount,
                description: text,
                date: _date,
              )
              : initial.copyWith(
                type: _incomeType,
                amount: amount,
                description: () => text,
                date: _date,
              );
    } else {
      final initial = widget.initialSpending;
      result =
          initial == null
              ? SpendingEntity(
                category: _spendingCategory!,
                amount: amount,
                description: description,
                date: _date,
              )
              : initial.copyWith(
                category: _spendingCategory,
                amount: amount,
                description: () => description,
                date: _date,
              );
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final noun = _isIncome ? 'Income' : 'Spending';

    return Container(
      height: size.height * 0.85,
      width: double.infinity,
      // The keyboard inset goes on the outer padding, so the scroll viewport
      // ends above the keyboard and a focused field scrolls into view.
      padding: EdgeInsets.fromLTRB(20.r, 20.r, 20.r, keyboard),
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
              widget.isEditing ? 'Edit $noun' : 'Add $noun',
              style: TextStyle(
                color: AppColors.black,
                fontSize: 24.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 10.h),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('transaction-form-scroll'),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(
                  top: 10.h,
                  // The home indicator only matters while the keyboard is down.
                  bottom: (keyboard > 0 ? 0 : safeBottom) + 20.h,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Category',
                      style: TextStyle(
                        color: AppColors.lightBlack,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    _categoryChips(),
                    if (_showCategoryError && !_hasCategory)
                      Padding(
                        padding: EdgeInsets.only(top: 8.h, left: 12.w),
                        child: Text(
                          TransactionFormSheet.categoryRequired,
                          key: const ValueKey('transaction-category-error'),
                          style: TextStyle(
                            color: CupertinoColors.systemRed,
                            fontSize: 12.sp,
                          ),
                        ),
                      ),
                    SizedBox(height: 24.h),
                    CustomTextField(
                      key: const ValueKey('transaction-amount'),
                      title: 'Amount ($_currencyLabel)',
                      hintedText: 'Enter your amount',
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [DecimalAmountFormatter()],
                      textInputAction: TextInputAction.next,
                      validator: Validators.validateAmount,
                    ),
                    SizedBox(height: 20.h),
                    CustomTextField(
                      key: const ValueKey('transaction-description'),
                      title:
                          _isIncome ? 'Description (optional)' : 'Description',
                      hintedText: 'Enter description',
                      controller: _descriptionController,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      validator:
                          _isIncome
                              ? (value) =>
                                  (value?.trim().isEmpty ?? true)
                                      ? null
                                      : Validators.validateDescription(value)
                              : Validators.validateDescription,
                    ),
                    SizedBox(height: 20.h),
                    CustomTextField(
                      key: const ValueKey('transaction-date'),
                      title: 'Date',
                      hintedText: 'Choose a date',
                      controller: _dateController,
                      readOnly: true,
                      icon: CupertinoIcons.calendar,
                      onTap: _pickDate,
                      onIconTap: _pickDate,
                      validator:
                          (_) =>
                              _date.isAfter(_now())
                                  ? TransactionFormSheet.futureDate
                                  : null,
                    ),
                    SizedBox(height: 30.h),
                    CupertinoButton(
                      key: const ValueKey('transaction-save'),
                      sizeStyle: CupertinoButtonSize.large,
                      minimumSize: Size(double.infinity, 10.h),
                      borderRadius: BorderRadius.circular(25.r),
                      color: _accent,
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryChips() {
    final List<Widget> chips;
    if (_isIncome) {
      chips = [
        for (final type in IncomeType.values)
          _CategoryChip(
            key: ValueKey('transaction-category-${type.name}'),
            label: type.label,
            icon: type.categoryIcon,
            selected: _incomeType == type,
            accent: _accent,
            onTap: () => setState(() => _incomeType = type),
          ),
      ];
    } else {
      chips = [
        for (final category in SpendingCategory.values)
          _CategoryChip(
            key: ValueKey('transaction-category-${category.name}'),
            label: category.label,
            icon: category.categoryIcon,
            selected: _spendingCategory == category,
            accent: _accent,
            onTap: () => setState(() => _spendingCategory = category),
          ),
      ];
    }
    return Wrap(spacing: 10.w, runSpacing: 10.h, children: chips);
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final CategoryIcon icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _CategoryChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      // The child's semantics are excluded, so the tap is declared here.
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimensionCupertino,
          ),
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          decoration: BoxDecoration(
            color:
                selected
                    ? accent.withValues(alpha: 0.2)
                    : CupertinoColors.transparent,
            border: Border.all(
              color: selected ? accent : AppColors.black,
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(25.r),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon.build(size: 18.r, color: accent),
              SizedBox(width: 6.w),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.black,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
