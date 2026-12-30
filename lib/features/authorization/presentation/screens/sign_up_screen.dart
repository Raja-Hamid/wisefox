import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/config/features.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_entity.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/widgets/auth_page.dart';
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

  /// The email of the sign-up in flight, for the "Check your inbox" text.
  String _submittedEmail = '';

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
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
      DialogHelpers.showLoading(context, 'Creating your account');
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
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: AuthPage(
            title: 'Create your account',
            subtitle:
                AppFeatures.socialLogin
                    ? 'Use your email, or continue with a social account.'
                    : 'Start tracking your money today.',
            compact: true,
            children: [
              RoundedTextField(
                hintText: 'First name',
                prefixIcon: CupertinoIcons.person,
                controller: _firstNameController,
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.givenName],
                validator: Validators.validateName,
              ),
              SizedBox(height: 14.h),
              RoundedTextField(
                hintText: 'Last name',
                prefixIcon: CupertinoIcons.person,
                controller: _lastNameController,
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.familyName],
                validator: Validators.validateName,
              ),
              SizedBox(height: 14.h),
              RoundedTextField(
                hintText: 'Email',
                prefixIcon: CupertinoIcons.mail,
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: Validators.validateEmail,
              ),
              SizedBox(height: 14.h),
              RoundedTextField(
                hintText: 'Password',
                prefixIcon: CupertinoIcons.lock,
                controller: _passwordController,
                obscureText: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: Validators.validatePassword,
              ),
              SizedBox(height: 14.h),
              RoundedTextField(
                hintText: 'Confirm password',
                prefixIcon: CupertinoIcons.lock,
                controller: _confirmPasswordController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                onSubmitted: (_) => _submit(),
                spaceBelow: 110.h,
                validator:
                    (value) => Validators.validateConfirmPassword(
                      value,
                      _passwordController.text,
                    ),
              ),
              SizedBox(height: 24.h),
              AuroraButton(label: 'Create account', onPressed: _submit),
              const SocialRow(label: 'Or sign up with'),
              SizedBox(height: 12.h),
              AuthSwitchLink(
                key: const ValueKey('sign-in-link'),
                question: 'Already have an account?',
                action: 'Sign in',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
