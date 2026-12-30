import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_sheet.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/utils/transaction_period.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/amount_entry.dart';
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

/// The Add money / Withdraw form for a savings goal: the amount typed on the
/// number pad, a date and an optional note.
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
    return showAuroraSheet<ContributionEntry>(
      context,
      ContributionSheet(
        isWithdrawal: isWithdrawal,
        maxAmount: maxAmount,
        currency: currency,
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
  final _noteFocus = FocusNode();

  /// The contribution time: now, or local midnight of an earlier picked day.
  late DateTime _date;

  /// Set by the first failed save; fields then re-validate as they change.
  bool _submitted = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _setDate(_now());
    _noteFocus.addListener(_onNoteFocus);
  }

  double _keyboard = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Android's Back hides the keyboard but keeps the focus: drop it, so the
    // number pad comes back.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (_keyboard > 0 && keyboard == 0 && _noteFocus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _noteFocus.unfocus();
      });
    }
    _keyboard = keyboard;
  }

  /// The number pad makes room for the keyboard while the note is typed.
  void _onNoteFocus() {
    if (mounted) setState(() {});
  }

  void _setDate(DateTime value) {
    final now = _now();
    final isToday = dateOnly(value) == dateOnly(now);
    _date = isToday ? now : dateOnly(value);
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
    _noteFocus.unfocus();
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
      if (_validateAmount(_amountController.text) != null) _noteFocus.unfocus();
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
    _noteFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isWithdrawal ? 'Withdraw' : 'Add money';
    final max = formatMoney(widget.maxAmount, currency: widget.currency);
    // Also while the keyboard slides away: the pad has no room until then.
    final typing =
        _noteFocus.hasFocus || MediaQuery.viewInsetsOf(context).bottom > 0;
    return Form(
      key: _formKey,
      autovalidateMode:
          _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
      child: AuroraSheet(
        title: title,
        header: Padding(
          padding: EdgeInsets.only(top: 6.h, bottom: 6.h),
          child: Column(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Back from the note to the number pad.
                onTap: typing ? _noteFocus.unfocus : null,
                child: AmountDisplay(
                  key: const ValueKey('contribution-amount'),
                  controller: _amountController,
                  currency: widget.currency,
                  validator: _validateAmount,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                widget.isWithdrawal
                    ? 'Available: $max'
                    : 'Left to reach the goal: $max',
                key: const ValueKey('contribution-max'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 14.sp),
              ),
            ],
          ),
        ),
        footer: Column(
          children: [
            // Pinned with the button, so it stays reachable when the fields
            // scroll.
            if (!typing) ...[
              AmountKeypad(controller: _amountController),
              SizedBox(height: 10.h),
            ],
            AuroraButton(
              key: const ValueKey('contribution-save'),
              label: title,
              onPressed: _save,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 8.h),
            _NoteRow(
              key: const ValueKey('contribution-note'),
              controller: _noteController,
              focusNode: _noteFocus,
              validator: _validateNote,
            ),
            // "Today" goes stale at midnight.
            MinuteTicker(
              builder:
                  (_) => _DateRow(
                    key: const ValueKey('contribution-date'),
                    value: recentDayName(_date, _now()) ?? shortDate(_date),
                    onTap: _pickDate,
                  ),
            ),
          ],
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
            minHeight: math.max(54.h, kMinInteractiveDimensionCupertino),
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
            padding: EdgeInsets.symmetric(vertical: 4.h),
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

/// The optional note, typed in place on the system keyboard.
class _NoteRow extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String? Function(String?) validator;

  const _NoteRow({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      validator: (_) => validator(controller.text),
      builder:
          (field) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: focusNode.requestFocus,
            child: _DetailRow(
              icon: CupertinoIcons.pencil,
              label: 'Note',
              error: field.errorText,
              value: Semantics(
                label: 'Note (optional)',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimensionCupertino,
                  ),
                  child: CupertinoTextField(
                    controller: controller,
                    focusNode: focusNode,
                    onChanged: field.didChange,
                    placeholder: 'Optional',
                    placeholderStyle: _valueStyle.copyWith(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w400,
                    ),
                    style: _valueStyle,
                    textAlign: TextAlign.right,
                    textAlignVertical: TextAlignVertical.center,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    cursorColor: AppColors.indigo,
                    decoration: null,
                    padding: EdgeInsets.symmetric(vertical: 10.h),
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
  final String value;
  final VoidCallback onTap;

  const _DateRow({super.key, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Date, $value',
      // The child's semantics are excluded, so the tap is declared here.
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _DetailRow(
          icon: CupertinoIcons.calendar,
          label: 'Date',
          value: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _valueStyle,
          ),
        ),
      ),
    );
  }
}
