import 'package:equatable/equatable.dart';

/// Returned on the Left side of an Either by repositories and use cases.
class Failure extends Equatable {
  final String message;

  const Failure([this.message = 'An unexpected error occurred.']);

  @override
  List<Object?> get props => [message];
}
