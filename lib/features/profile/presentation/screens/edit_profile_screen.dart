import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/core/common/widgets/rounded_gradient_button.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/features/profile/presentation/widgets/close_route.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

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
          return CupertinoPageScaffold(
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
                              fontWeight: FontWeight.w700,
                              fontSize: 22.sp,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(width: 28.w),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: 100.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Stack(
                          children: [
                            UserAvatar(
                              firstName: state.profile?.firstName,
                              size: 120.r,
                            ),
                            Positioned(
                              right: 0,
                              bottom: 8.h,
                              child: GestureDetector(
                                key: const ValueKey('edit-profile-photo'),
                                // Photo upload arrives in Phase 6.
                                onTap:
                                    () => DialogHelpers.showToast(
                                      context,
                                      'Changing your photo is coming soon.',
                                    ),
                                child: Container(
                                  decoration: BoxDecoration(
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
                          ],
                        ),
                        SizedBox(height: 25.h),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 30.w),
                          child: Text(
                            'Update your profile information. Changes\nwill reflect immediately.',
                            style: TextStyle(
                              color: AppColors.lightGreyish,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        SizedBox(height: 45.h),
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CustomTextField(
                                      title: 'First Name',
                                      hintedText: 'Enter your first name',
                                      controller: _firstNameController,
                                      prefixIcon: CupertinoIcons.person,
                                      keyboardType: TextInputType.name,
                                      textInputAction: TextInputAction.next,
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
                                      textInputAction: TextInputAction.done,
                                      autofillHints: const [
                                        AutofillHints.familyName,
                                      ],
                                      validator: Validators.validateName,
                                      onSubmitted: (_) => _submit(context),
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
          );
        },
      ),
    );
  }
}
