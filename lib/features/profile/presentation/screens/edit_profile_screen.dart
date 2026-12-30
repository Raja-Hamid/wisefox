import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/profile/data/datasources/avatar_image_source.dart';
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

  static const introText = 'Your name and photo, as shown on Home.';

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
          return KeyboardAware(builder: _page);
        },
      ),
    );
  }

  Widget _page(BuildContext context, bool keyboardOpen) {
    return AuroraPage(
      titleBar: const AuroraTitleBar(title: 'Edit profile'),
      // With the keyboard open only the title row stays, so on a short
      // screen the focused field still has room above the keyboard.
      header: Column(
        children: [
          if (!keyboardOpen) ...[
            SizedBox(height: 18.h),
            _EditableAvatar(onChangePhoto: () => _changePhoto(context)),
            SizedBox(height: 16.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Text(
                EditProfileScreen.introText,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.haze, fontSize: 14.sp),
              ),
            ),
            SizedBox(height: 14.h),
          ],
        ],
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            24.w,
            16.h,
            24.w,
            MediaQuery.paddingOf(context).bottom + 32.h,
          ),
          // One box, not a lazy list: a field scrolled away must stay in the
          // form.
          sliver: SliverToBoxAdapter(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomTextField(
                    title: 'First name',
                    hintedText: 'Enter your first name',
                    controller: _firstNameController,
                    prefixIcon: CupertinoIcons.person,
                    keyboardType: TextInputType.name,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.givenName],
                    validator: Validators.validateName,
                  ),
                  SizedBox(height: 16.h),
                  CustomTextField(
                    title: 'Last name',
                    hintedText: 'Enter your last name',
                    controller: _lastNameController,
                    prefixIcon: CupertinoIcons.person,
                    keyboardType: TextInputType.name,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.familyName],
                    validator: Validators.validateName,
                    onSubmitted: (_) => _submit(context),
                  ),
                  SizedBox(height: 28.h),
                  AuroraButton(
                    label: 'Save profile',
                    onPressed: () => _submit(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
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
        final size = 112.r;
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
                  // Opaque over an initial, which would tangle with the
                  // spinner; a photo still shows through.
                  color: AppColors.night.withValues(
                    alpha: avatarUrlOf(state.profile) == null ? 1 : .78,
                  ),
                ),
                child: CupertinoActivityIndicator(
                  color: AppColors.white,
                  radius: 14.r,
                ),
              ),
            Positioned(
              right: 0,
              bottom: 0,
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
                      child: Opacity(
                        opacity: busy ? .5 : 1,
                        child: IconCircle(
                          size: 34.r,
                          background: AppColors.white,
                          child: Icon(
                            CupertinoIcons.camera_fill,
                            color: AppColors.indigo,
                            size: 18.r,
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
