import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/features/profile/presentation/widgets/close_route.dart';
import 'package:wisefox/features/profile/presentation/widgets/keyboard_aware.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  static const introText =
      'Enter your current password, then choose a new one.';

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
      child: KeyboardAware(builder: _page),
    );
  }

  Widget _page(BuildContext context, bool keyboardOpen) {
    final foxWidth = 84.r;
    return AuroraPage(
      titleBar: const AuroraTitleBar(title: 'Change password'),
      fox: !keyboardOpen,
      foxX: 0.5,
      foxWidth: foxWidth,
      // With the keyboard open only the title row stays, so on a short
      // screen the focused field still has room above the keyboard.
      header: Column(
        children: [
          if (!keyboardOpen) ...[
            SizedBox(height: 12.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Text(
                ChangePasswordScreen.introText,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.haze, fontSize: 15.sp),
              ),
            ),
            // Room for the fox.
            SizedBox(height: foxWidth),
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
                    key: const ValueKey('current-password-field'),
                    title: 'Current password',
                    hintedText: '',
                    controller: _currentPasswordController,
                    prefixIcon: CupertinoIcons.lock,
                    obscureText: true,
                    showObscureToggle: true,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.password],
                    validator: _validateCurrent,
                  ),
                  SizedBox(height: 16.h),
                  CustomTextField(
                    key: const ValueKey('new-password-field'),
                    title: 'New password',
                    hintedText: '8+ characters',
                    controller: _passwordController,
                    prefixIcon: CupertinoIcons.lock,
                    obscureText: true,
                    showObscureToggle: true,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    validator: _validateNew,
                  ),
                  SizedBox(height: 16.h),
                  CustomTextField(
                    key: const ValueKey('confirm-password-field'),
                    title: 'Confirm new password',
                    hintedText: '',
                    controller: _confirmPasswordController,
                    prefixIcon: CupertinoIcons.lock,
                    obscureText: true,
                    showObscureToggle: true,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.newPassword],
                    validator:
                        (value) => Validators.validateConfirmPassword(
                          value,
                          _passwordController.text,
                        ),
                    onSubmitted: (_) => _submit(context),
                  ),
                  SizedBox(height: 28.h),
                  AuroraButton(
                    label: 'Change password',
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
