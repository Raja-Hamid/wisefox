import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/reauthenticate_use_case.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/domain/usecases/delete_account_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/fetch_profile_data_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/remove_avatar_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/sign_out_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_currency_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_password_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_profile_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/upload_avatar_use_case.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final FetchProfileDataUseCase fetchProfileDataUseCase;
  final UpdateProfileUseCase updateProfileUseCase;
  final UpdatePasswordUseCase updatePasswordUseCase;
  final ReauthenticateUseCase reauthenticateUseCase;
  final UploadAvatarUseCase uploadAvatarUseCase;
  final RemoveAvatarUseCase removeAvatarUseCase;
  final UpdateCurrencyUseCase updateCurrencyUseCase;
  final DeleteAccountUseCase deleteAccountUseCase;
  final SignOutUseCase signOutUseCase;

  int _nextActionId = 0;

  ProfileBloc({
    required this.fetchProfileDataUseCase,
    required this.updateProfileUseCase,
    required this.updatePasswordUseCase,
    required this.reauthenticateUseCase,
    required this.uploadAvatarUseCase,
    required this.removeAvatarUseCase,
    required this.updateCurrencyUseCase,
    required this.deleteAccountUseCase,
    required this.signOutUseCase,
  }) : super(const ProfileState()) {
    on<ProfileLoadEvent>(_onLoad, transformer: droppable());
    on<ProfileMutationEvent>(_onMutation, transformer: sequential());
  }

  Future<void> _onLoad(
    ProfileLoadEvent event,
    Emitter<ProfileState> emit,
  ) async {
    // Only a first load (no data yet) shows the loading status; a refresh
    // keeps the current profile on screen.
    if (state.profile == null) {
      emit(state.copyWith(status: ProfileStatus.loading, clearLoadError: true));
    }
    final result = await fetchProfileDataUseCase(NoParams());
    result.fold(
      (failure) => emit(
        state.copyWith(
          status:
              state.profile == null
                  ? ProfileStatus.failure
                  : ProfileStatus.ready,
          loadError: _message(failure),
        ),
      ),
      (profile) => emit(
        state.copyWith(
          status: ProfileStatus.ready,
          profile: profile,
          clearLoadError: true,
        ),
      ),
    );
  }

  Future<void> _onMutation(
    ProfileMutationEvent event,
    Emitter<ProfileState> emit,
  ) async {
    switch (event) {
      case ProfileUpdated():
        await _replaceProfile(
          emit,
          ProfileOperation.updateProfile,
          'Profile updated successfully.',
          () => updateProfileUseCase(
            UpdateProfileParams(
              firstName: event.firstName.trim(),
              lastName: event.lastName.trim(),
            ),
          ),
        );
      case AvatarChanged():
        await _replaceProfile(
          emit,
          ProfileOperation.changeAvatar,
          'Profile photo updated.',
          () => uploadAvatarUseCase(
            UploadAvatarParams(
              bytes: event.bytes,
              contentType: event.contentType,
            ),
          ),
        );
      case AvatarRemoved():
        await _replaceProfile(
          emit,
          ProfileOperation.removeAvatar,
          'Profile photo removed.',
          () => removeAvatarUseCase(NoParams()),
        );
      case CurrencyChanged():
        await _replaceProfile(
          emit,
          ProfileOperation.changeCurrency,
          'Currency set to ${event.code.trim().toUpperCase()}.',
          () => updateCurrencyUseCase(UpdateCurrencyParams(code: event.code)),
        );
      case PasswordChangeRequested():
        await _onPasswordChange(event, emit);
      case AccountDeletionRequested():
        await _endSession(
          emit,
          ProfileOperation.deleteAccount,
          'Your account has been deleted.',
          () => deleteAccountUseCase(NoParams()),
        );
      case SignOutRequested():
        await _endSession(
          emit,
          ProfileOperation.signOut,
          'Signed out.',
          () => signOutUseCase(NoParams()),
        );
      default:
        break;
    }
  }

  /// Runs a mutation that returns the updated profile row and, on success,
  /// replaces [ProfileState.profile] with it.
  Future<void> _replaceProfile(
    Emitter<ProfileState> emit,
    ProfileOperation operation,
    String successMessage,
    Future<Either<Failure, ProfileEntity>> Function() run,
  ) async {
    emit(_pending(operation));
    final result = await run();
    result.fold(
      (failure) => emit(_failed(operation, failure)),
      (profile) => emit(
        state.copyWith(
          status: ProfileStatus.ready,
          profile: profile,
          clearLoadError: true,
          action: _action(ProfileActionKind.success, operation, successMessage),
        ),
      ),
    );
  }

  Future<void> _onPasswordChange(
    PasswordChangeRequested event,
    Emitter<ProfileState> emit,
  ) async {
    const operation = ProfileOperation.changePassword;
    emit(_pending(operation));

    final current = event.currentPassword;
    if (current != null) {
      final email = state.profile?.email;
      if (email == null || email.isEmpty) {
        emit(
          _failed(
            operation,
            const Failure('Could not verify your current password.'),
          ),
        );
        return;
      }
      final verified = await reauthenticateUseCase(
        ReauthenticateParams(email: email, currentPassword: current),
      );
      if (verified.isLeft()) {
        emit(_failed(operation, verified.getLeft().toNullable()!));
        return;
      }
    }

    final result = await updatePasswordUseCase(
      UpdatePasswordParams(password: event.newPassword),
    );
    result.fold(
      (failure) => emit(_failed(operation, failure)),
      (_) => emit(
        state.copyWith(
          action: _action(
            ProfileActionKind.success,
            operation,
            'Password updated successfully.',
          ),
        ),
      ),
    );
  }

  /// Sign-out and account deletion. On success the profile is cleared so
  /// nothing of this user survives into the next session; navigation is left
  /// to the session gate. A failed deletion reloads the profile first, since
  /// it may have removed the photo before failing.
  Future<void> _endSession(
    Emitter<ProfileState> emit,
    ProfileOperation operation,
    String successMessage,
    Future<Either<Failure, Unit>> Function() run,
  ) async {
    emit(_pending(operation));
    final result = await run();
    final failure = result.getLeft().toNullable();
    if (failure == null) {
      emit(
        ProfileState(
          action: _action(ProfileActionKind.success, operation, successMessage),
        ),
      );
      return;
    }
    if (operation == ProfileOperation.deleteAccount) {
      // A failed deletion may already have cleared the photo (the path goes
      // first), so reload the row before reporting; a failed reload keeps
      // what is shown.
      final reloaded = await fetchProfileDataUseCase(NoParams());
      final profile = reloaded.toNullable();
      if (profile != null) {
        emit(_failed(operation, failure).copyWith(profile: profile));
        return;
      }
    }
    emit(_failed(operation, failure));
  }

  ProfileState _pending(ProfileOperation operation) {
    return state.copyWith(
      action: _action(ProfileActionKind.pending, operation, ''),
    );
  }

  /// Keeps the current profile and reports [failure].
  ProfileState _failed(ProfileOperation operation, Failure failure) {
    return state.copyWith(
      action: _action(ProfileActionKind.failure, operation, _message(failure)),
    );
  }

  ProfileAction _action(
    ProfileActionKind kind,
    ProfileOperation operation,
    String message,
  ) {
    return ProfileAction(
      id: ++_nextActionId,
      kind: kind,
      operation: operation,
      message: message,
    );
  }

  static String _message(Failure failure) => failure.displayMessage;
}
