import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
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

  /// Validates the controllers' text directly. `CustomTextField` only learns
  /// its value from `onChanged`, so a prefilled field that was never edited
  /// would fail `FormState.validate()` (fixed in Phase 3). Errors are still
  /// shown through the form when something is actually invalid.
  bool _isValid() {
    final valid =
        Validators.validateName(_firstNameController.text) == null &&
        Validators.validateName(_lastNameController.text) == null;
    if (!valid) _formKey.currentState?.validate();
    return valid;
  }

  static String _initial(ProfileEntity? entity) {
    final name = entity?.firstName?.trim() ?? '';
    return name.isEmpty ? '?' : name[0].toUpperCase();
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
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () => Navigator.of(context).pop(),
                            child: Icon(
                              CupertinoIcons.back,
                              size: 28.sp,
                              color: AppColors.white,
                            ),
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
                            Container(
                              padding: EdgeInsets.all(45.r),
                              decoration: BoxDecoration(
                                color: AppColors.purple,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                _initial(state.profile),
                                style: TextStyle(
                                  color: AppColors.white,
                                  fontSize: 50.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 15.h,
                              child: GestureDetector(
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
                                onTap: () {},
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
                                      validator:
                                          (value) =>
                                              Validators.validateName(value),
                                    ),
                                    SizedBox(height: 15.h),
                                    CustomTextField(
                                      title: 'Last Name',
                                      hintedText: 'Enter your last name',
                                      controller: _lastNameController,
                                      validator:
                                          (value) =>
                                              Validators.validateName(value),
                                    ),
                                    SizedBox(height: 30.h),
                                    RoundedGradientButton(
                                      title: 'Update',
                                      onPressed: () {
                                        final bloc =
                                            context.read<ProfileBloc>();
                                        if (bloc.state.isBusy) return;
                                        if (_isValid()) {
                                          bloc.add(
                                            ProfileUpdated(
                                              firstName:
                                                  _firstNameController.text
                                                      .trim(),
                                              lastName:
                                                  _lastNameController.text
                                                      .trim(),
                                            ),
                                          );
                                        }
                                      },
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
