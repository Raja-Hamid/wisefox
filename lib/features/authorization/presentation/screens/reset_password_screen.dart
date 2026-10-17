import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/common/widgets/rounded_gradient_button.dart';
import 'package:wisefox/features/authorization/presentation/widgets/rounded_text_field.dart';

/// Password reset in two steps on one screen: send the 6-digit code to an
/// email, then enter the code with the new password.
///
/// It never navigates on success: saving the password ends the recovery
/// session ([RecoveryFinished]) and the session gate opens the app. Leaving
/// before the password is saved sends [RecoveryAbandoned], which signs the
/// recovery session out, so the user stays signed out.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _codeFormKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  late final SessionBloc _sessionBloc;

  /// The email the code was sent to; null while on the email step.
  String? _codeSentTo;

  @override
  void initState() {
    super.initState();
    _sessionBloc = context.read<SessionBloc>();
  }

  @override
  void dispose() {
    // Leaving mid-reset abandons recovery; a no-op unless a code was
    // verified and the password not yet saved (RecoveryFinished came first).
    _sessionBloc.add(const RecoveryAbandoned());
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  static String? _validateCode(String? value) {
    final code = value?.trim() ?? '';
    if (code.isEmpty) return 'Enter the code from the email';
    if (!RegExp(r'^\d{6}$').hasMatch(code)) return 'The code has 6 digits';
    return null;
  }

  void _sendCode() {
    if (!_emailFormKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      PasswordResetRequested(email: _emailController.text.trim()),
    );
  }

  void _resendCode() {
    final email = _codeSentTo;
    if (email == null) return;
    context.read<AuthBloc>().add(PasswordResetRequested(email: email));
  }

  void _submitCode() {
    final email = _codeSentTo;
    if (email == null || !_codeFormKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      RecoveryCodeSubmitted(
        email: email,
        code: _codeController.text.trim(),
        newPassword: _passwordController.text,
      ),
    );
  }

  bool _isMine(AuthOperation? operation) =>
      operation == AuthOperation.requestPasswordReset ||
      operation == AuthOperation.resetPassword;

  void _onAuthState(BuildContext context, AuthState state) {
    final action = state.action;
    if (state.isSubmitting) {
      DialogHelpers.showLoading(
        context,
        state.pending == AuthOperation.resetPassword
            ? 'Resetting Password'
            : 'Sending Code',
      );
      return;
    }
    if (action == null) return;
    if (action.isFailure) {
      DialogHelpers.showError(context, action.message);
      return;
    }
    switch (action.operation) {
      case AuthOperation.requestPasswordReset:
        setState(
          () => _codeSentTo = _codeSentTo ?? _emailController.text.trim(),
        );
        DialogHelpers.showSuccess(context, action.message);
      case AuthOperation.resetPassword:
        DialogHelpers.closeDialog(context);
        _sessionBloc.add(const RecoveryFinished());
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final codeStep = _codeSentTo != null;
    return BlocListener<AuthBloc, AuthState>(
      listenWhen:
          (previous, current) =>
              (_isMine(current.pending) &&
                  previous.pending != current.pending) ||
              (AuthState.actionChanged(previous, current) &&
                  _isMine(current.action!.operation)),
      listener: _onAuthState,
      child: CupertinoPageScaffold(
        child: BackgroundGradient(
          child: Padding(
            padding: EdgeInsets.only(
              top: 100.h,
              right: 30.w,
              left: 30.w,
              bottom: 30.h,
            ),
            child: Column(
              children: [
                Text(
                  'Reset Password',
                  style: TextStyle(
                    color: AppColors.offWhite,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 20.h),
                Text(
                  codeStep
                      ? 'Enter the 6-digit code we sent to\n$_codeSentTo and choose a new password.'
                      : 'Enter your email address and we’ll send\nyou a code to reset your password.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.offWhite, fontSize: 16.sp),
                ),
                SizedBox(height: 25.h),
                Expanded(
                  child: codeStep ? _buildCodeForm() : _buildEmailForm(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailForm() {
    return Form(
      key: _emailFormKey,
      child: ListView(
        children: [
          RoundedTextField(
            hintText: 'Email',
            icon: 'assets/icons/Email.svg',
            controller: _emailController,
            validator: (value) => Validators.validateEmail(value),
          ),
          SizedBox(height: 25.h),
          RoundedGradientButton(title: 'Send Code', onPressed: _sendCode),
        ],
      ),
    );
  }

  Widget _buildCodeForm() {
    return Form(
      key: _codeFormKey,
      child: ListView(
        children: [
          RoundedTextField(
            hintText: 'Code',
            icon: 'assets/icons/Lock.svg',
            controller: _codeController,
            validator: _validateCode,
          ),
          SizedBox(height: 20.h),
          RoundedTextField(
            hintText: 'New Password',
            icon: 'assets/icons/Lock.svg',
            controller: _passwordController,
            obscureText: true,
            validator: (value) => Validators.validatePassword(value),
          ),
          SizedBox(height: 20.h),
          RoundedTextField(
            hintText: 'Confirm Password',
            icon: 'assets/icons/Lock.svg',
            controller: _confirmPasswordController,
            obscureText: true,
            validator:
                (value) => Validators.validateConfirmPassword(
                  value,
                  _passwordController.text,
                ),
          ),
          SizedBox(height: 25.h),
          RoundedGradientButton(
            title: 'Reset Password',
            onPressed: _submitCode,
          ),
          SizedBox(height: 10.h),
          Center(
            child: CupertinoButton(
              onPressed: _resendCode,
              child: Text(
                'Resend code',
                style: TextStyle(color: AppColors.lightGreen),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
