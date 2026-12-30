import 'package:equatable/equatable.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';

/// Load status of the profile itself. Mutations never change it; they report
/// through [ProfileState.action].
enum ProfileStatus { initial, loading, ready, failure }

/// A change the user can make from the profile screens: the origin of a
/// [ProfileAction], so a screen can react only to its own results.
enum ProfileOperation {
  updateProfile,
  changePassword,
  changeAvatar,
  removeAvatar,
  changeCurrency,
  deleteAccount,
  signOut,
}

/// [pending] is emitted when a change starts (show a loading dialog); the
/// other kinds end that change.
enum ProfileActionKind { pending, success, failure }

/// One-shot progress/result of a mutation. [id] is new and increasing for
/// every action, so a listener fires once per action:
/// `listenWhen: ProfileState.actionChanged`.
class ProfileAction extends Equatable {
  final int id;
  final ProfileActionKind kind;
  final ProfileOperation operation;
  final String message;

  const ProfileAction({
    required this.id,
    required this.kind,
    required this.operation,
    required this.message,
  });

  bool get isPending => kind == ProfileActionKind.pending;

  bool get isSuccess => kind == ProfileActionKind.success;

  bool get isFailure => kind == ProfileActionKind.failure;

  @override
  List<Object?> get props => [id, kind, operation, message];
}

class ProfileState extends Equatable {
  final ProfileStatus status;
  final ProfileEntity? profile;

  /// Why the last fetch failed. Shown inline; never as a dialog.
  final String? loadError;

  /// The progress or result of the last mutation.
  final ProfileAction? action;

  const ProfileState({
    this.status = ProfileStatus.initial,
    this.profile,
    this.loadError,
    this.action,
  });

  bool get isLoading => status == ProfileStatus.loading;

  bool get hasProfile => profile != null;

  /// True while a mutation is running.
  bool get isBusy => action?.isPending ?? false;

  /// True while a photo upload or removal is running. Edit Profile shows a
  /// spinner over the avatar instead of a loading dialog.
  bool get isAvatarBusy => isBusy && isAvatarOperation(action!.operation);

  static bool isAvatarOperation(ProfileOperation operation) =>
      operation == ProfileOperation.changeAvatar ||
      operation == ProfileOperation.removeAvatar;

  /// `listenWhen` helper: true when a new [action] was emitted.
  static bool actionChanged(ProfileState previous, ProfileState current) =>
      current.action != null && previous.action?.id != current.action!.id;

  /// `listenWhen` helper: true when the profile row changed to a new value.
  /// The shell uses it to forward the profile to `DashboardBloc`.
  static bool profileChanged(ProfileState previous, ProfileState current) =>
      current.profile != null && previous.profile != current.profile;

  ProfileState copyWith({
    ProfileStatus? status,
    ProfileEntity? profile,
    String? loadError,
    bool clearLoadError = false,
    ProfileAction? action,
  }) {
    return ProfileState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      loadError: clearLoadError ? null : (loadError ?? this.loadError),
      action: action ?? this.action,
    );
  }

  @override
  List<Object?> get props => [status, profile, loadError, action];
}
