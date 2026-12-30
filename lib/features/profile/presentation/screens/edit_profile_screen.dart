import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/profile/data/datasources/avatar_image_source.dart';
import 'package:wisefox/core/common/widgets/rounded_gradient_button.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/features/profile/presentation/utils/avatar_url.dart';
import 'package:wisefox/features/profile/presentation/widgets/close_route.dart';
import 'package:wisefox/features/profile/presentation/widgets/keyboard_aware.dart';

/// What the camera button's action sheet resolves to.
enum PhotoAction { camera, gallery, remove }

class EditProfileScreen extends StatefulWidget {
  /// Where new photos come from; defaults to the [AvatarImageSource]
  /// registered in DI.
  final AvatarImageSource? imageSource;

  const EditProfileScreen({super.key, this.imageSource});

  static const photoSheetTitle = 'Profile photo';
  static const takePhotoLabel = 'Take photo';
  static const chooseFromLibraryLabel = 'Choose from library';
  static const removePhotoLabel = 'Remove photo';

  /// One paragraph that wraps on its own (no hard line break).
  static const introText =
      'Update your profile information. Changes will reflect immediately.';

  /// The message shown when the camera or photo library can't be opened.
  static String pickErrorMessage(Object error, AvatarSourceKind kind) {
    final denied =
        error is PlatformException &&
        (error.code == 'camera_access_denied' ||
            error.code == 'photo_access_denied');
    final what = switch (kind) {
      AvatarSourceKind.camera => 'the camera',
      AvatarSourceKind.gallery => 'your photos',
    };
    return denied
        ? 'Allow WiseFox to use $what in Settings, then try again.'
        : "Couldn't open $what. Please try again.";
  }

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  bool _prefilled = false;
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final profile = context.read<ProfileBloc>().state.profile;
    if (profile != null) _setProfileData(profile);
    _uploadLostPhoto();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    super.dispose();
  }

  void _setProfileData(ProfileEntity entity) {
    _firstNameController.text = entity.firstName ?? '';
    _lastNameController.text = entity.lastName ?? '';
    _prefilled = true;
  }

  AvatarImageSource get _imageSource =>
      widget.imageSource ?? di<AvatarImageSource>();

  /// On Android the system may destroy WiseFox while the camera is open; the
  /// app then restarts on Home and the photo waits in the picker. Upload it
  /// the next time this screen opens.
  Future<void> _uploadLostPhoto() async {
    final bloc = context.read<ProfileBloc>();
    final PickedAvatar? picked;
    try {
      picked = await _imageSource.retrieveLost();
    } catch (_) {
      return; // Nothing to recover is not worth an error dialog.
    }
    if (picked == null || bloc.isClosed) return;
    bloc.add(
      AvatarChanged(bytes: picked.bytes, contentType: picked.contentType),
    );
  }

  Future<void> _changePhoto(BuildContext context) async {
    final bloc = context.read<ProfileBloc>();
    if (bloc.state.isBusy) return;
    final hasPhoto = (bloc.state.profile?.avatarPath ?? '').isNotEmpty;
    final choice = await DialogHelpers.showActionSheet<PhotoAction>(
      context,
      title: EditProfileScreen.photoSheetTitle,
      actions: [
        (EditProfileScreen.takePhotoLabel, false, PhotoAction.camera),
        (EditProfileScreen.chooseFromLibraryLabel, false, PhotoAction.gallery),
        if (hasPhoto)
          (EditProfileScreen.removePhotoLabel, true, PhotoAction.remove),
      ],
    );
    if (choice == null || !context.mounted) return;

    final kind = switch (choice) {
      PhotoAction.camera => AvatarSourceKind.camera,
      PhotoAction.gallery => AvatarSourceKind.gallery,
      PhotoAction.remove => null,
    };
    if (kind == null) {
      if (!bloc.isClosed) bloc.add(const AvatarRemoved());
      return;
    }

    final PickedAvatar? picked;
    try {
      picked = await _imageSource.pick(kind);
    } catch (e) {
      if (context.mounted) {
        DialogHelpers.showError(
          context,
          EditProfileScreen.pickErrorMessage(e, kind),
        );
      }
      return;
    }
    // Cancelled. The upload itself still runs if this screen was closed,
    // but not once the session ended while the picker was open (the shell
    // closed the bloc).
    if (picked == null || bloc.isClosed) return;
    bloc.add(
      AvatarChanged(bytes: picked.bytes, contentType: picked.contentType),
    );
  }

  void _submit(BuildContext context) {
    final bloc = context.read<ProfileBloc>();
    if (bloc.state.isBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    bloc.add(
      ProfileUpdated(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        // Prefill once if the profile arrives after this screen opened.
        BlocListener<ProfileBloc, ProfileState>(
          listenWhen: (_, current) => !_prefilled && current.profile != null,
          listener: (context, state) => _setProfileData(state.profile!),
        ),
        // Dialogs come from ProfileFeedbackListener; this screen only closes
        // itself after its own edit succeeds.
        BlocListener<ProfileBloc, ProfileState>(
          listenWhen:
              (previous, current) =>
                  ProfileState.actionChanged(previous, current) &&
                  current.action!.isSuccess &&
                  current.action!.operation == ProfileOperation.updateProfile,
          listener: (context, state) => closeRoute(context),
        ),
      ],
      child: BlocBuilder<ProfileBloc, ProfileState>(
        buildWhen: (previous, current) => previous.profile != current.profile,
        builder: (context, state) {
          return KeyboardAware(
            builder:
                (context, keyboardOpen) => CupertinoPageScaffold(
                  child: BackgroundGradient(
                    child: Stack(
                      children: [
                        Positioned(
                          top: MediaQuery.of(context).padding.top + 8.h,
                          left: 0,
                          right: 0,
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10.w),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                BackChevronButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                                Text(
                                  'Edit Profile',
                                  style: TextStyle(
                                    color: AppColors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 22.sp,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                SizedBox(width: 28.w),
                              ],
                            ),
                          ),
                        ),
                        // With the keyboard open the header art is dropped and the
                        // form card moves up under the title, so on a short screen
                        // the focused field still has room above the keyboard.
                        Padding(
                          padding: EdgeInsets.only(
                            top: keyboardOpen ? compactFormTop(context) : 100.h,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (!keyboardOpen) ...[
                                _EditableAvatar(
                                  onChangePhoto: () => _changePhoto(context),
                                ),
                                SizedBox(height: 25.h),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 30.w,
                                  ),
                                  child: Text(
                                    EditProfileScreen.introText,
                                    style: TextStyle(
                                      color: AppColors.lightGreyish,
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                SizedBox(height: 45.h),
                              ],
                              Expanded(
                                child: Container(
                                  padding: EdgeInsets.all(30.r),
                                  width: double.infinity,
                                  height: double.infinity,
                                  decoration: BoxDecoration(
                                    color: AppColors.eggWhite,
                                    borderRadius: BorderRadius.only(
                                      topLeft: Radius.circular(30.0.r),
                                      topRight: Radius.circular(30.0.r),
                                    ),
                                  ),
                                  child: SingleChildScrollView(
                                    child: Form(
                                      key: _formKey,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          CustomTextField(
                                            title: 'First Name',
                                            hintedText: 'Enter your first name',
                                            controller: _firstNameController,
                                            prefixIcon: CupertinoIcons.person,
                                            keyboardType: TextInputType.name,
                                            textInputAction:
                                                TextInputAction.next,
                                            autofillHints: const [
                                              AutofillHints.givenName,
                                            ],
                                            validator: Validators.validateName,
                                          ),
                                          SizedBox(height: 15.h),
                                          CustomTextField(
                                            title: 'Last Name',
                                            hintedText: 'Enter your last name',
                                            controller: _lastNameController,
                                            prefixIcon: CupertinoIcons.person,
                                            keyboardType: TextInputType.name,
                                            textInputAction:
                                                TextInputAction.done,
                                            autofillHints: const [
                                              AutofillHints.familyName,
                                            ],
                                            validator: Validators.validateName,
                                            onSubmitted:
                                                (_) => _submit(context),
                                          ),
                                          SizedBox(height: 30.h),
                                          RoundedGradientButton(
                                            title: 'Update',
                                            onPressed: () => _submit(context),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          );
        },
      ),
    );
  }
}

/// The avatar with its camera button. While a photo upload or removal runs,
/// a spinner covers the avatar and the button is disabled.
class _EditableAvatar extends StatelessWidget {
  final VoidCallback onChangePhoto;

  const _EditableAvatar({required this.onChangePhoto});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      buildWhen:
          (previous, current) =>
              previous.profile != current.profile ||
              previous.isAvatarBusy != current.isAvatarBusy,
      builder: (context, state) {
        final busy = state.isAvatarBusy;
        final size = 120.r;
        return Stack(
          children: [
            UserAvatar(
              firstName: state.profile?.firstName,
              avatarUrl: avatarUrlOf(state.profile),
              size: size,
            ),
            if (busy)
              Container(
                key: const ValueKey('edit-profile-photo-uploading'),
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.black.withValues(alpha: 0.45),
                ),
                child: CupertinoActivityIndicator(
                  color: AppColors.white,
                  radius: 14.r,
                ),
              ),
            Positioned(
              right: 0,
              bottom: 8.h,
              child: Semantics(
                button: true,
                enabled: !busy,
                label: 'Change profile photo',
                child: GestureDetector(
                  key: const ValueKey('edit-profile-photo'),
                  behavior: HitTestBehavior.opaque,
                  onTap: busy ? null : onChangePhoto,
                  // A 44 px target that reaches up and left over the
                  // avatar; the small white badge stays in the corner.
                  child: SizedBox.square(
                    dimension: kMinInteractiveDimensionCupertino,
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.white,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(5.r),
                          child: Icon(
                            CupertinoIcons.camera_fill,
                            color: AppColors.black,
                            size: 20.sp,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
