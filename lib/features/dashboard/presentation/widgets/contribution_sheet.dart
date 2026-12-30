import 'package:equatable/equatable.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/dashboard/presentation/utils/decimal_amount_formatter.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';

/// What [ContributionSheet] closes with. [amount] is always positive; the
/// caller negates it for a withdrawal.
class ContributionEntry extends Equatable {
  final double amount;
  final DateTime date;

  /// Trimmed; `null` when left empty.
  final String? note;

  const ContributionEntry({
    required this.amount,
    required this.date,
    this.note,
  });

  @override
  List<Object?> get props => [amount, date, note];
}

/// The Add money / Withdraw form for a savings goal.
///
/// The amount must be valid ([Validators.validateAmount]) and at most
/// [maxAmount] (what is left to reach the target for a deposit, the saved
/// amount for a withdrawal). The date defaults to now and cannot be in the
/// future.
class ContributionSheet extends StatefulWidget {
  final bool isWithdrawal;
  final double maxAmount;
  final String currency;

  /// Fixes "now" in tests.
  final DateTime Function()? clock;

  const ContributionSheet({
    super.key,
    required this.isWithdrawal,
    required this.maxAmount,
    this.currency = 'PKR',
    this.clock,
  });

  /// Opens the sheet in a modal popup; resolves to the entry, or `null` when
  /// dismissed.
  static Future<ContributionEntry?> show(
    BuildContext context, {
    required bool isWithdrawal,
    required double maxAmount,
    String currency = 'PKR',
  }) {
    return showCupertinoModalPopup<ContributionEntry>(
      context: context,
      builder:
          (context) => CupertinoPopupSurface(
            isSurfacePainted: true,
            child: ContributionSheet(
              isWithdrawal: isWithdrawal,
              maxAmount: maxAmount,
              currency: currency,
            ),
          ),
    );
  }

  /// Whether [amount] is more than [max], compared in whole cents (as the
  /// database does), so float error in [max] (`150.7 - 100.5` is
  /// `50.19999999999999`) never refuses the exact remainder.
  static bool exceedsMax(double amount, double max) =>
      (amount * 100).round() > (max * 100).round();

  @override
  State<ContributionSheet> createState() => _ContributionSheetState();
}

class _ContributionSheetState extends State<ContributionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _dateController = TextEditingController();

  /// The contribution time: now, or local midnight of an earlier picked day.
  late DateTime _date;

  /// Set by the first failed save; fields then re-validate as they change.
  bool _submitted = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _setDate(_now());
  }

  void _setDate(DateTime value) {
    final now = _now();
    final isToday = dateOnly(value) == dateOnly(now);
    _date = isToday ? now : dateOnly(value);
    _dateController.text = shortDate(_date);
  }

  String? _validateAmount(String? value) {
    final error = Validators.validateAmount(value);
    if (error != null) return error;
    if (ContributionSheet.exceedsMax(
      double.parse(value!.trim()),
      widget.maxAmount,
    )) {
      final max = formatMoney(widget.maxAmount, currency: widget.currency);
      return widget.isWithdrawal
          ? 'You can withdraw at most $max'
          : 'Only $max is left to reach the goal';
    }
    return null;
  }

  String? _validateNote(String? value) {
    final note = value?.trim() ?? '';
    if (note.runes.length > Validators.maxDescriptionLength) {
      return 'Note must be at most ${Validators.maxDescriptionLength} '
          'characters';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final today = dateOnly(_now());
    await showSheetDatePicker(
      context,
      initial: dateOnly(_date),
      minimumDate: DateTime(2000),
      maximumDate: today,
      onChanged: (value) {
        if (mounted) setState(() => _setDate(value));
      },
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      setState(() => _submitted = true);
      return;
    }
    final note = _noteController.text.trim();
    Navigator.of(context).pop(
      ContributionEntry(
        amount: double.parse(_amountController.text.trim()),
        date: _date,
        note: note.isEmpty ? null : note,
      ),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final symbol = currencySymbolOf(widget.currency);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final title = widget.isWithdrawal ? 'Withdraw' : 'Add money';
    final maxLabel =
        widget.isWithdrawal
            ? 'Available: '
                '${formatMoney(widget.maxAmount, currency: widget.currency)}'
            : 'Left to reach the goal: '
                '${formatMoney(widget.maxAmount, currency: widget.currency)}';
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
              title,
              style: TextStyle(
                color: AppColors.black,
                fontSize: 24.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              maxLabel,
              key: const ValueKey('contribution-max'),
              style: TextStyle(color: AppColors.darkGrey, fontSize: 13.sp),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 30.h),
                    CustomTextField(
                      key: const ValueKey('contribution-amount'),
                      title: 'Amount ($symbol)',
                      hintedText: 'Enter Amount',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [DecimalAmountFormatter()],
                      textInputAction: TextInputAction.next,
                      controller: _amountController,
                      validator: _validateAmount,
                    ),
                    SizedBox(height: 20.h),
                    CustomTextField(
                      key: const ValueKey('contribution-date'),
                      title: 'Date',
                      hintedText: 'Select a date',
                      controller: _dateController,
                      readOnly: true,
                      onTap: _pickDate,
                    ),
                    SizedBox(height: 20.h),
                    CustomTextField(
                      key: const ValueKey('contribution-note'),
                      title: 'Note (optional)',
                      hintedText: 'Add a note',
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      controller: _noteController,
                      validator: _validateNote,
                    ),
                    SizedBox(height: 30.h),
                  ],
                ),
              ),
            ),
            SizedBox(height: 10.h),
            CupertinoButton(
              key: const ValueKey('contribution-save'),
              sizeStyle: CupertinoButtonSize.large,
              minimumSize: Size(double.infinity, 10.h),
              borderRadius: BorderRadius.circular(25.r),
              color: AppColors.purple,
              onPressed: _save,
              child: Text(
                title,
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
}
