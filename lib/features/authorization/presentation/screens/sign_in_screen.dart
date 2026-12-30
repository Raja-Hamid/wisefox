import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/reset_password_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_up_screen.dart';
import 'package:wisefox/features/authorization/presentation/widgets/auth_page.dart';
import 'package:wisefox/features/authorization/presentation/widgets/rounded_text_field.dart';
import 'package:wisefox/features/authorization/presentation/widgets/social_row.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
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
          DialogHelpers.showLoading(context, 'Signing in');
        } else if (action != null && action.isFailure) {
          DialogHelpers.showError(context, action.message);
        } else {
          DialogHelpers.closeDialog(context);
        }
      },
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: AuthPage(
            title: 'Welcome back',
            subtitle: 'Sign in to see where your money is.',
            showBack: false,
            children: [
              RoundedTextField(
                hintText: 'Email',
                prefixIcon: CupertinoIcons.mail,
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [
                  AutofillHints.email,
                  AutofillHints.username,
                ],
                validator: Validators.validateEmail,
              ),
              SizedBox(height: 14.h),
              RoundedTextField(
                hintText: 'Password',
                prefixIcon: CupertinoIcons.lock,
                controller: _passwordController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _submit(),
                validator: Validators.validatePassword,
                // Forgot password and the button.
                spaceBelow: 170.h,
              ),
              SizedBox(height: 8.h),
              Align(
                alignment: Alignment.centerRight,
                child: CupertinoButton(
                  padding: EdgeInsets.only(left: 12.w),
                  minimumSize: const Size.square(
                    kMinInteractiveDimensionCupertino,
                  ),
                  onPressed:
                      () =>
                          Navigator.push(context, ResetPasswordScreen.route()),
                  child: Text(
                    'Forgot password?',
                    style: TextStyle(
                      color: AppColors.link,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              AuroraButton(label: 'Sign in', onPressed: _submit),
              const SocialRow(label: 'Or sign in with'),
              SizedBox(height: 18.h),
              AuthSwitchLink(
                key: const ValueKey('sign-up-link'),
                question: 'New here?',
                action: 'Create an account',
                onPressed: () => Navigator.push(context, SignUpScreen.route()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
