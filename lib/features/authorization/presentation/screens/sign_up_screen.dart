import 'package:flutter/gestures.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/config/features.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/common/widgets/rounded_gradient_button.dart';
import 'package:wisefox/features/authorization/presentation/widgets/rounded_text_field.dart';
import 'package:wisefox/features/authorization/presentation/widgets/social_row.dart';

class SignUpScreen extends StatefulWidget {
  static CupertinoPageRoute<void> route() =>
      CupertinoPageRoute<void>(builder: (context) => const SignUpScreen());
  const SignUpScreen({super.key});

  /// Shown when the backend wants the email confirmed before the first
  /// sign-in. Built here, never from the server's reply, so no user id can
  /// leak into it.
  static String checkInboxMessage(String email) =>
      email.isEmpty
          ? 'Check your inbox to confirm your email, then sign in.'
          : 'Check your inbox: we sent a confirmation link to $email. '
              'Confirm it, then sign in.';

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  late final TapGestureRecognizer _signInTap =
      TapGestureRecognizer()..onTap = () => Navigator.of(context).maybePop();

  /// The email of the sign-up in flight, for the "Check your inbox" text.
  String _submittedEmail = '';

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _signInTap.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    _submittedEmail = _emailController.text.trim();
    context.read<AuthBloc>().add(
      SignUpRequested(
        entity: AuthEntity(
          firstName: _firstNameController.text.trim(),
          lastName: _lastNameController.text.trim(),
          email: _submittedEmail,
        ),
        password: _passwordController.text,
      ),
    );
  }

  void _onAuthState(BuildContext context, AuthState state) {
    final action = state.action;
    if (state.pending == AuthOperation.signUp) {
      DialogHelpers.showLoading(context, 'Signing Up');
    } else if (action == null) {
      return;
    } else if (action.isFailure) {
      DialogHelpers.showError(context, action.message);
    } else if (state.signUpResult?.needsEmailConfirmation ?? false) {
      // No session yet: tell the user to confirm, then go back to Sign In.
      DialogHelpers.showSuccess(
        context,
        SignUpScreen.checkInboxMessage(_submittedEmail),
        onPressed: () {
          if (context.mounted) Navigator.of(context).maybePop();
        },
      );
    } else {
      // A session opened: the gate opens the app (this screen may already
      // be gone) and flags the welcome toast for the shell.
      DialogHelpers.closeDialog(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen:
          (previous, current) =>
              AuthState.started(previous, current, AuthOperation.signUp) ||
              (AuthState.actionChanged(previous, current) &&
                  current.action!.operation == AuthOperation.signUp),
      listener: _onAuthState,
      child: CupertinoPageScaffold(
        child: BackgroundGradient(
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(30.w, 20.h, 30.w, 20.h),
              child: Column(
                children: [
                  Text(
                    'Create Account',
                    style: TextStyle(
                      color: AppColors.offWhite,
                      fontSize: 30.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 5.h),
                  Text(
                    AppFeatures.socialLogin
                        ? 'Sign up with your email and password\nor continue with a social account'
                        : 'Sign up with your email and password',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.offWhite,
                      fontSize: 16.sp,
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Expanded(
                    child: Form(
                      key: _formKey,
                      child: AutofillGroup(
                        child: ListView(
                          children: [
                            RoundedTextField(
                              hintText: 'First Name',
                              prefixIcon: CupertinoIcons.person,
                              controller: _firstNameController,
                              keyboardType: TextInputType.name,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.givenName],
                              validator: Validators.validateName,
                            ),
                            SizedBox(height: 20.h),
                            RoundedTextField(
                              hintText: 'Last Name',
                              prefixIcon: CupertinoIcons.person,
                              controller: _lastNameController,
                              keyboardType: TextInputType.name,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.familyName],
                              validator: Validators.validateName,
                            ),
                            SizedBox(height: 20.h),
                            RoundedTextField(
                              hintText: 'Email',
                              icon: AppAssets.email,
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              validator: Validators.validateEmail,
                            ),
                            SizedBox(height: 20.h),
                            RoundedTextField(
                              hintText: 'Password',
                              icon: AppAssets.lock,
                              controller: _passwordController,
                              obscureText: true,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.newPassword],
                              validator: Validators.validatePassword,
                            ),
                            SizedBox(height: 20.h),
                            RoundedTextField(
                              hintText: 'Confirm Password',
                              icon: AppAssets.lock,
                              controller: _confirmPasswordController,
                              obscureText: true,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.newPassword],
                              onSubmitted: (_) => _submit(),
                              validator:
                                  (value) => Validators.validateConfirmPassword(
                                    value,
                                    _passwordController.text,
                                  ),
                            ),
                            SizedBox(height: 25.h),
                            RoundedGradientButton(
                              title: 'Sign Up',
                              onPressed: _submit,
                            ),
                            const SocialRow(label: 'Or sign up with'),
                            SizedBox(height: 25.h),
                            Center(
                              child: RichText(
                                text: TextSpan(
                                  style: DefaultTextStyle.of(
                                    context,
                                  ).style.copyWith(fontSize: 14.sp),
                                  children: [
                                    const TextSpan(
                                      text: 'Already have an account? ',
                                      style: TextStyle(
                                        color: AppColors.offWhite,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'Sign In',
                                      style: const TextStyle(
                                        color: AppColors.lightGreen,
                                      ),
                                      recognizer: _signInTap,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
