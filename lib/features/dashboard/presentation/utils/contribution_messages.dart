import 'package:wisefox/core/utilities/formatters.dart';

final _overdraw = RegExp(
  r'^Withdrawal of (\d+(?:\.\d+)?) exceeds the saved amount of (\d+(?:\.\d+)?)$',
);

/// `add_saving_contribution` refuses an overdraw with raw numbers
/// ("Withdrawal of 600 exceeds the saved amount of 500"). This rewrites that
/// message with [formatMoney] in the user's [currency]
/// ("Withdrawal of $600 exceeds the saved amount of $500"); any other
/// message is returned unchanged.
String contributionFailureMessage(String message, {required String currency}) {
  final match = _overdraw.firstMatch(message.trim());
  if (match == null) return message;
  final withdrawal = double.parse(match.group(1)!);
  final saved = double.parse(match.group(2)!);
  return 'Withdrawal of ${formatMoney(withdrawal, currency: currency)} '
      'exceeds the saved amount of ${formatMoney(saved, currency: currency)}';
}
