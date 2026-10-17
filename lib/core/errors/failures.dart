import 'package:equatable/equatable.dart';

/// Returned on the Left side of an Either by repositories and use cases.
class Failure extends Equatable {
  final String message;

  static const genericMessage = 'An unexpected error occurred.';

  const Failure([this.message = genericMessage]);

  /// [message] as it may be shown to the user: a blank message, or one that
  /// leaks a raw object (`Instance of 'PostgrestException'`), becomes
  /// [genericMessage].
  String get displayMessage {
    final text = message.trim();
    if (text.isEmpty || text.contains('Instance of')) return genericMessage;
    return text;
  }

  @override
  List<Object?> get props => [message];
}
