import 'package:flutter/services.dart';

/// The amount-input policy shared by every money field (transaction form,
/// savings sheet, contribution sheet).
///
/// It keeps the text to digits, one decimal point and an optional leading
/// minus (so a negative paste is reported by the validator instead of being
/// silently changed). Whitespace is dropped. A comma is handled as follows:
///
/// * one comma, no point and at most 2 digits after it (`12,5`, `7,25`, or a
///   comma just typed on a comma-decimal keyboard) is the decimal point;
/// * commas that group thousands (`2,500`, `1,234,567.89`) are removed;
/// * anything else (`1,2,3`, `12.5,`) is refused and the old text is kept.
///
/// So `2,500` is read as 2500, never as 2.5.
class DecimalAmountFormatter extends TextInputFormatter {
  static final RegExp _allowed = RegExp(r'^-?\d*\.?\d*$');
  static final RegExp _decimalComma = RegExp(r'^-?\d*,\d{0,2}$');
  static final RegExp _grouped = RegExp(r'^-?\d{1,3}(,\d{3})+(\.\d*)?$');
  static final RegExp _space = RegExp(r'\s');

  const DecimalAmountFormatter();

  /// [text] in the accepted form, or `null` when it cannot be read as an
  /// amount.
  static String? normalize(String text) => _normalize(text)?.text;

  static ({String text, bool stripCommas})? _normalize(String raw) {
    final text = raw.replaceAll(_space, '');
    if (!text.contains(',')) {
      return _allowed.hasMatch(text) ? (text: text, stripCommas: false) : null;
    }
    if (_decimalComma.hasMatch(text)) {
      return (text: text.replaceFirst(',', '.'), stripCommas: false);
    }
    if (_grouped.hasMatch(text)) {
      return (text: text.replaceAll(',', ''), stripCommas: true);
    }
    return null;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final result = _normalize(newValue.text);
    if (result == null) return oldValue;
    if (result.text == newValue.text) return newValue;

    int map(int offset) {
      if (offset < 0) return offset;
      final prefix = newValue.text.substring(
        0,
        offset.clamp(0, newValue.text.length),
      );
      var removed = _space.allMatches(prefix).length;
      if (result.stripCommas) removed += ','.allMatches(prefix).length;
      return (offset - removed).clamp(0, result.text.length);
    }

    final selection = newValue.selection;
    return TextEditingValue(
      text: result.text,
      selection:
          selection.isValid
              ? selection.copyWith(
                baseOffset: map(selection.baseOffset),
                extentOffset: map(selection.extentOffset),
              )
              : TextSelection.collapsed(offset: result.text.length),
    );
  }
}
