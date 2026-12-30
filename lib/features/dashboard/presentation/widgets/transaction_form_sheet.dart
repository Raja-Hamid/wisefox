import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_sheet.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/utils/transaction_period.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/amount_entry.dart';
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
///
/// The amount is typed on the sheet's own number pad. The pad makes way for
/// the system keyboard while the description has focus.
class TransactionFormSheet extends StatefulWidget {
  final TransactionKind kind;
  final IncomeEntity? initialIncome;
  final SpendingEntity? initialSpending;

  /// ISO code, shown as its symbol before the amount.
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
      showAuroraSheet<T>(context, sheet);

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
  final _descriptionFocus = FocusNode();
  final _categoryKey = GlobalKey();
  final _descriptionKey = GlobalKey();
  final _dateField = GlobalKey<FormFieldState<DateTime>>();

  IncomeType? _incomeType;
  SpendingCategory? _spendingCategory;
  late DateTime _date;
  bool _showCategoryError = false;

  /// Set by the first failed Save: from then on fields re-validate as they
  /// change, so a corrected value clears its error at once.
  bool _submitted = false;

  bool get _isIncome => widget.kind == TransactionKind.income;

  DateTime _now() => (widget.clock ?? DateTime.now)();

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
    _descriptionFocus.addListener(_onDescriptionFocus);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  double _keyboard = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Android's Back hides the keyboard but keeps the focus: drop it, so the
    // number pad comes back.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (_keyboard > 0 && keyboard == 0 && _descriptionFocus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _descriptionFocus.unfocus();
      });
    }
    _keyboard = keyboard;
  }

  void _onDescriptionFocus() {
    if (mounted) setState(() {});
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
    setState(() => _date = date);
    _dateField.currentState?.didChange(date);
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
                        key: const ValueKey('transaction-date-done'),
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
    if (!fieldsValid || !_hasCategory) {
      _showFirstError();
      return;
    }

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

  /// Scrolls to the topmost error; small screens can hide it. The number pad
  /// comes back when the amount needs fixing.
  void _showFirstError() {
    final GlobalKey target;
    if (Validators.validateAmount(_amountController.text) != null) {
      // The amount is pinned above the fields, so it is always in view.
      _descriptionFocus.unfocus();
      return;
    } else if (!_hasCategory) {
      target = _categoryKey;
    } else if (_validateDescription(_descriptionController.text) != null) {
      target = _descriptionKey;
    } else {
      target = _dateField;
    }
    // After the frame that adds the error text, so that is in view too.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = target.currentContext;
      if (context == null || !context.mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 200),
        alignment: target == _categoryKey ? 0 : 1,
      );
    });
  }

  String? _validateDescription(String? value) =>
      _isIncome && (value?.trim().isEmpty ?? true)
          ? null
          : Validators.validateDescription(value);

  @override
  Widget build(BuildContext context) {
    final noun = _isIncome ? 'income' : 'spending';
    // Also while the keyboard slides away: the pad has no room until then.
    final typing =
        _descriptionFocus.hasFocus ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
    // Tall phones have room to spare above the pinned number pad.
    final roomy =
        !typing &&
        MediaQuery.sizeOf(context).height >= 780 &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.15;

    return Form(
      key: _formKey,
      autovalidateMode:
          _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
      child: AuroraSheet(
        title: widget.isEditing ? 'Edit $noun' : 'Add $noun',
        scrollKey: const ValueKey('transaction-form-scroll'),
        header: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Back from the description to the number pad.
          onTap: typing ? _descriptionFocus.unfocus : null,
          child: Padding(
            padding: EdgeInsets.only(top: roomy ? 8.h : 0, bottom: 6.h),
            child: AmountDisplay(
              key: const ValueKey('transaction-amount'),
              controller: _amountController,
              currency: widget.currency,
              validator: Validators.validateAmount,
            ),
          ),
        ),
        footer: Column(
          children: [
            // Pinned with Save, so it stays reachable when the fields scroll.
            if (!typing) ...[
              AmountKeypad(controller: _amountController),
              SizedBox(height: 10.h),
            ],
            AuroraButton(
              key: const ValueKey('transaction-save'),
              label: 'Save $noun',
              onPressed: _save,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: roomy ? 16.h : 4.h),
            KeyedSubtree(key: _categoryKey, child: _categories()),
            if (_showCategoryError && !_hasCategory)
              Padding(
                padding: EdgeInsets.only(top: 8.h),
                child: Text(
                  TransactionFormSheet.categoryRequired,
                  key: const ValueKey('transaction-category-error'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.danger, fontSize: 13.sp),
                ),
              ),
            SizedBox(height: roomy ? 20.h : 8.h),
            KeyedSubtree(
              key: _descriptionKey,
              child: _DescriptionRow(
                key: const ValueKey('transaction-description'),
                controller: _descriptionController,
                focusNode: _descriptionFocus,
                hint: _isIncome ? 'Optional' : 'What was it for?',
                validator: _validateDescription,
              ),
            ),
            _DateRow(
              key: const ValueKey('transaction-date'),
              fieldKey: _dateField,
              value: recentDayName(_date, _now()) ?? shortDate(_date),
              onTap: _pickDate,
              validator:
                  () =>
                      _date.isAfter(_now())
                          ? TransactionFormSheet.futureDate
                          : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _categories() {
    return _CategoryGrid(
      children:
          _isIncome
              ? [
                for (final type in IncomeType.values)
                  _CategoryChoice(
                    key: ValueKey('transaction-category-${type.name}'),
                    label: type.label,
                    shortLabel:
                        type == IncomeType.pocketMoney
                            ? 'Pocket money'
                            : type.label,
                    icon: type.categoryIcon,
                    tint: type.tint,
                    selected: _incomeType == type,
                    onTap: () => setState(() => _incomeType = type),
                  ),
              ]
              : [
                for (final category in SpendingCategory.values)
                  _CategoryChoice(
                    key: ValueKey('transaction-category-${category.name}'),
                    label: category.label,
                    shortLabel: switch (category) {
                      SpendingCategory.transportation => 'Transport',
                      SpendingCategory.entertainment => 'Fun',
                      _ => category.label,
                    },
                    icon: category.categoryIcon,
                    tint: category.tint,
                    selected: _spendingCategory == category,
                    onTap: () => setState(() => _spendingCategory = category),
                  ),
              ],
    );
  }
}

/// The category choices, five in a row, or fewer when large text needs the
/// width.
class _CategoryGrid extends StatelessWidget {
  final List<Widget> children;

  const _CategoryGrid({required this.children});

  @override
  Widget build(BuildContext context) {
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
        return Wrap(
          alignment: WrapAlignment.center,
          runSpacing: 10.h,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// A round category button: tinted, or solid indigo when [selected].
class _CategoryChoice extends StatelessWidget {
  /// The full name, for screen readers.
  final String label;

  /// What fits under the circle.
  final String shortLabel;
  final CategoryIcon icon;
  final CategoryTint tint;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChoice({
    super.key,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.tint,
    required this.selected,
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
                  color: selected ? AppColors.indigo : tint.background,
                  shape: BoxShape.circle,
                ),
                child: icon.build(
                  size: 24.r,
                  color: selected ? AppColors.white : tint.foreground,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                shortLabel,
                textAlign: TextAlign.center,
                maxLines: 2,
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

/// The frame of a detail row: an icon and [label], the [value] at the right,
/// a hairline, and the [error] underneath.
class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget value;
  final String? error;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: BoxConstraints(
            minHeight:
                58.h < kMinInteractiveDimensionCupertino
                    ? kMinInteractiveDimensionCupertino
                    : 58.h,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: error == null ? AppColors.line : AppColors.danger,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 19.r, color: AppColors.muted),
              SizedBox(width: 12.w),
              // The value names itself for screen readers.
              ExcludeSemantics(
                child: Text(
                  label,
                  style: TextStyle(color: AppColors.muted, fontSize: 15.sp),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(child: value),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: EdgeInsets.only(top: 4.h, bottom: 4.h),
            child: Text(
              error,
              textAlign: TextAlign.right,
              style: TextStyle(color: AppColors.danger, fontSize: 13.sp),
            ),
          ),
      ],
    );
  }
}

TextStyle get _valueStyle => TextStyle(
  color: AppColors.ink,
  fontSize: 15.sp,
  fontWeight: FontWeight.w600,
);

/// The description, typed in place on the system keyboard.
class _DescriptionRow extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final String? Function(String?) validator;

  const _DescriptionRow({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      initialValue: controller.text,
      validator: (_) => validator(controller.text),
      builder:
          (field) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: focusNode.requestFocus,
            child: _DetailRow(
              icon: CupertinoIcons.pencil,
              label: 'Description',
              error: field.errorText,
              value: Semantics(
                label: 'Description',
                // A text field keeps a caret's width free after its text;
                // shifted by it, the text lines up with the date below.
                child: Transform.translate(
                  offset: Offset(controller.text.isEmpty ? 0 : 3, 0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: kMinInteractiveDimensionCupertino,
                    ),
                    child: CupertinoTextField(
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: field.didChange,
                      placeholder: hint,
                      placeholderStyle: _valueStyle.copyWith(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w400,
                      ),
                      style: _valueStyle,
                      textAlign: TextAlign.right,
                      textAlignVertical: TextAlignVertical.center,
                      textInputAction: TextInputAction.done,
                      cursorColor: AppColors.indigo,
                      decoration: null,
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                    ),
                  ),
                ),
              ),
            ),
          ),
    );
  }
}

/// The date, which opens the date picker.
class _DateRow extends StatelessWidget {
  /// Tell it when the date changed (`didChange`), so its error is rechecked.
  final GlobalKey<FormFieldState<DateTime>> fieldKey;
  final String value;
  final VoidCallback onTap;
  final String? Function() validator;

  const _DateRow({
    super.key,
    required this.fieldKey,
    required this.value,
    required this.onTap,
    required this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return FormField<DateTime>(
      key: fieldKey,
      validator: (_) => validator(),
      builder:
          (field) => Semantics(
            button: true,
            label: [
              'Date, $value',
              if (field.hasError) field.errorText!,
            ].join(', '),
            // The child's semantics are excluded, so the tap is declared
            // here.
            onTap: onTap,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: _DetailRow(
                icon: CupertinoIcons.calendar,
                label: 'Date',
                error: field.errorText,
                value: Text(
                  value,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _valueStyle,
                ),
              ),
            ),
          ),
    );
  }
}
