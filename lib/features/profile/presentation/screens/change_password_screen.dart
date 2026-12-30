import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/core/common/widgets/rounded_gradient_button.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/features/profile/presentation/widgets/close_route.dart';
import 'package:wisefox/features/profile/presentation/widgets/keyboard_aware.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _currentPasswordController =
      TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  static String? _validateCurrent(String? value) =>
      (value ?? '').isEmpty ? 'Please enter your current password' : null;

  String? _validateNew(String? value) {
    final error = Validators.validatePassword(value);
    if (error != null) return error;
    if (value == _currentPasswordController.text) {
      return 'New password must be different from the current one';
    }
    return null;
  }

  void _submit(BuildContext context) {
    final bloc = context.read<ProfileBloc>();
    if (bloc.state.isBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    bloc.add(
      PasswordChangeRequested(
        currentPassword: _currentPasswordController.text,
        newPassword: _passwordController.text,
      ),
    );
  }

  void _clear() {
    _currentPasswordController.clear();
    _passwordController.clear();
    _confirmPasswordController.clear();
  }

  @override
  Widget build(BuildContext context) {
    // Dialogs come from ProfileFeedbackListener; this screen only closes
    // itself after its own password change succeeds.
    return BlocListener<ProfileBloc, ProfileState>(
      listenWhen:
          (previous, current) =>
              ProfileState.actionChanged(previous, current) &&
              current.action!.isSuccess &&
              current.action!.operation == ProfileOperation.changePassword,
      listener: (context, state) {
        _clear();
        closeRoute(context);
      },
      child: Builder(
        builder: (context) {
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
                                Expanded(
                                  child: Text(
                                    'Change Password',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 22.sp,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                // Same width as the back button, so the title
                                // stays centred.
                                const SizedBox(
                                  width: kMinInteractiveDimensionCupertino,
                                ),
                              ],
                            ),
                          ),
                        ),
                        // With the keyboard open the header art is dropped and the
                        // form card moves up under the title, so on a short screen
                        // the focused field still has room above the keyboard.
                        Padding(
                          padding: EdgeInsets.only(
                            top: keyboardOpen ? compactFormTop(context) : 125.h,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (!keyboardOpen) ...[
                                Image.asset(
                                  AppAssets.password,
                                  height: 150.r,
                                  width: 150.r,
                                ),
                                SizedBox(height: 25.h),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 30.w,
                                  ),
                                  child: Text(
                                    'Enter your current password, then choose\na new one.',
                                    style: TextStyle(
                                      color: AppColors.lightGreyish,
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                SizedBox(height: 30.h),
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
                                            key: const ValueKey(
                                              'current-password-field',
                                            ),
                                            title: 'Current Password',
                                            hintedText:
                                                'Enter your current password',
                                            controller:
                                                _currentPasswordController,
                                            prefixIcon: CupertinoIcons.lock,
                                            obscureText: true,
                                            showObscureToggle: true,
                                            textInputAction:
                                                TextInputAction.next,
                                            autofillHints: const [
                                              AutofillHints.password,
                                            ],
                                            validator: _validateCurrent,
                                          ),
                                          SizedBox(height: 15.h),
                                          CustomTextField(
                                            key: const ValueKey(
                                              'new-password-field',
                                            ),
                                            title: 'New Password',
                                            hintedText: 'Enter a new password',
                                            controller: _passwordController,
                                            prefixIcon: CupertinoIcons.lock,
                                            obscureText: true,
                                            showObscureToggle: true,
                                            textInputAction:
                                                TextInputAction.next,
                                            autofillHints: const [
                                              AutofillHints.newPassword,
                                            ],
                                            validator: _validateNew,
                                          ),
                                          SizedBox(height: 15.h),
                                          CustomTextField(
                                            key: const ValueKey(
                                              'confirm-password-field',
                                            ),
                                            title: 'Confirm New Password',
                                            hintedText:
                                                'Enter the new password again',
                                            controller:
                                                _confirmPasswordController,
                                            prefixIcon: CupertinoIcons.lock,
                                            obscureText: true,
                                            showObscureToggle: true,
                                            textInputAction:
                                                TextInputAction.done,
                                            autofillHints: const [
                                              AutofillHints.newPassword,
                                            ],
                                            validator:
                                                (value) =>
                                                    Validators.validateConfirmPassword(
                                                      value,
                                                      _passwordController.text,
                                                    ),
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
