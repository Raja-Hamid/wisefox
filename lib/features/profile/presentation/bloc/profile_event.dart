import 'dart:typed_data';

import 'package:equatable/equatable.dart';

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => [];
}

/// Fetches the profile. Started and Refreshed share one droppable handler,
/// so a second fetch while one is running is ignored.
abstract class ProfileLoadEvent extends ProfileEvent {
  const ProfileLoadEvent();
}

/// Dispatched once by the authenticated shell.
class ProfileStarted extends ProfileLoadEvent {
  const ProfileStarted();
}

class ProfileRefreshed extends ProfileLoadEvent {
  const ProfileRefreshed();
}

/// Changes made by the user. They share one sequential handler, so they run
/// one at a time in the order they were dispatched.
abstract class ProfileMutationEvent extends ProfileEvent {
  const ProfileMutationEvent();
}

class ProfileUpdated extends ProfileMutationEvent {
  final String firstName;
  final String lastName;

  const ProfileUpdated({required this.firstName, required this.lastName});

  @override
  List<Object?> get props => [firstName, lastName];
}

class PasswordChangeRequested extends ProfileMutationEvent {
  /// When given, the current password is verified first.
  final String? currentPassword;
  final String newPassword;

  const PasswordChangeRequested({
    this.currentPassword,
    required this.newPassword,
  });

  @override
  List<Object?> get props => [currentPassword, newPassword];
}

class AvatarChanged extends ProfileMutationEvent {
  final Uint8List bytes;

  /// `image/jpeg`, `image/png` or `image/webp`.
  final String contentType;

  const AvatarChanged({required this.bytes, required this.contentType});

  @override
  List<Object?> get props => [bytes, contentType];
}

class AvatarRemoved extends ProfileMutationEvent {
  const AvatarRemoved();
}

class CurrencyChanged extends ProfileMutationEvent {
  /// ISO 4217 code, e.g. `USD`.
  final String code;

  const CurrencyChanged(this.code);

  @override
  List<Object?> get props => [code];
}

class AccountDeletionRequested extends ProfileMutationEvent {
  const AccountDeletionRequested();
}

class SignOutRequested extends ProfileMutationEvent {
  const SignOutRequested();
}
