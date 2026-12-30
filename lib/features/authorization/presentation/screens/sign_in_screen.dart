import 'package:flutter/gestures.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/reset_password_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_up_screen.dart';
import 'package:wisefox/core/common/widgets/rounded_gradient_button.dart';
import 'package:wisefox/features/authorization/presentation/widgets/social_row.dart';
import 'package:wisefox/features/authorization/presentation/widgets/rounded_text_field.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  late final TapGestureRecognizer _signUpTap =
      TapGestureRecognizer()
        ..onTap = () => Navigator.push(context, SignUpScreen.route());

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _signUpTap.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      SignInRequested(
        entity: AuthEntity(email: _emailController.text.trim()),
        password: _passwordController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen:
          (previous, current) =>
              AuthState.started(previous, current, AuthOperation.signIn) ||
              (AuthState.actionChanged(previous, current) &&
                  current.action!.operation == AuthOperation.signIn),
      // Success only closes the dialog: the session gate opens the app.
      listener: (context, state) {
        final action = state.action;
        if (state.pending == AuthOperation.signIn) {
          DialogHelpers.showLoading(context, 'Signing In');
        } else if (action != null && action.isFailure) {
          DialogHelpers.showError(context, action.message);
        } else {
          DialogHelpers.closeDialog(context);
        }
      },
      child: CupertinoPageScaffold(
        child: BackgroundGradient(
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(30.w, 40.h, 30.w, 20.h),
              child: Column(
                children: [
                  Text(
                    'We Say Hello!',
                    style: TextStyle(
                      color: AppColors.offWhite,
                      fontSize: 30.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Text(
                    'Welcome Back. Use your email\nand password to log in',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.offWhite,
                      fontSize: 16.sp,
                    ),
                  ),
                  SizedBox(height: 25.h),
                  Expanded(
                    child: Form(
                      key: _formKey,
                      child: AutofillGroup(
                        child: ListView(
                          children: [
                            RoundedTextField(
                              hintText: 'Email',
                              icon: AppAssets.email,
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.email,
                                AutofillHints.username,
                              ],
                              validator: Validators.validateEmail,
                            ),
                            SizedBox(height: 20.h),
                            RoundedTextField(
                              hintText: 'Password',
                              icon: AppAssets.lock,
                              controller: _passwordController,
                              obscureText: true,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onSubmitted: (_) => _submit(),
                              validator: Validators.validatePassword,
                            ),
                            SizedBox(height: 10.h),
                            Align(
                              alignment: Alignment.centerRight,
                              child: CupertinoButton(
                                padding: EdgeInsets.zero,
                                child: Text(
                                  'Forgot password?',
                                  style: TextStyle(
                                    color: AppColors.lightGreen,
                                    fontSize: 14.sp,
                                  ),
                                ),
                                onPressed:
                                    () => Navigator.push(
                                      context,
                                      ResetPasswordScreen.route(),
                                    ),
                              ),
                            ),
                            SizedBox(height: 15.h),
                            RoundedGradientButton(
                              title: 'Sign In',
                              onPressed: _submit,
                            ),
                            const SocialRow(label: 'Or sign in with'),
                            SizedBox(height: 30.h),
                            Center(
                              child: RichText(
                                text: TextSpan(
                                  style: DefaultTextStyle.of(
                                    context,
                                  ).style.copyWith(fontSize: 14.sp),
                                  children: [
                                    const TextSpan(
                                      text: "Don't have an account? ",
                                      style: TextStyle(
                                        color: AppColors.offWhite,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'Sign Up',
                                      style: const TextStyle(
                                        color: AppColors.lightGreen,
                                      ),
                                      recognizer: _signUpTap,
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
