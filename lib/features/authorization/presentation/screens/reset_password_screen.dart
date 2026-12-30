import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/verify_reset_code_screen.dart';
import 'package:wisefox/features/authorization/presentation/widgets/auth_page.dart';
import 'package:wisefox/features/authorization/presentation/widgets/rounded_text_field.dart';

/// Step 1 of a password reset: send the 6-digit code to an email. Once it is
/// sent, [VerifyResetCodeScreen] is pushed for the code and new password.
///
/// Leaving sends [RecoveryAbandoned] (a no-op unless a code was verified and
/// the password not yet saved), so a verified code alone never opens the
/// app.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  static CupertinoPageRoute<void> route() =>
      CupertinoPageRoute<void>(builder: (_) => const ResetPasswordScreen());

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();

  late final SessionBloc _sessionBloc;

  /// The email of the request this screen sent and is waiting on. Null
  /// otherwise, so resends from [VerifyResetCodeScreen] (which reuse the
  /// same operation) are ignored here.
  String? _sendingTo;

  @override
  void initState() {
    super.initState();
    _sessionBloc = context.read<SessionBloc>();
  }

  @override
  void dispose() {
    _sessionBloc.add(const RecoveryAbandoned());
    _emailController.dispose();
    super.dispose();
  }

  void _sendCode() {
    if (!_formKey.currentState!.validate()) return;
    final email = _emailController.text.trim();
    _sendingTo = email;
    context.read<AuthBloc>().add(PasswordResetRequested(email: email));
  }

  bool _listenWhen(AuthState previous, AuthState current) =>
      _sendingTo != null &&
      (AuthState.started(
            previous,
            current,
            AuthOperation.requestPasswordReset,
          ) ||
          (AuthState.actionChanged(previous, current) &&
              current.action!.operation == AuthOperation.requestPasswordReset));

  void _onAuthState(BuildContext context, AuthState state) {
    if (state.pending == AuthOperation.requestPasswordReset) {
      DialogHelpers.showLoading(context, 'Sending code');
      return;
    }
    final action = state.action;
    final email = _sendingTo;
    if (action == null || email == null) return;
    _sendingTo = null;
    if (action.isFailure) {
      DialogHelpers.showError(context, action.message);
      return;
    }
    DialogHelpers.closeDialog(context);
    Navigator.of(context).push(VerifyResetCodeScreen.route(email: email));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: _listenWhen,
      listener: _onAuthState,
      child: Form(
        key: _formKey,
        // Back is the same as the system back gesture: leaving abandons the
        // reset (see dispose).
        child: AuthPage(
          title: 'Reset your password',
          subtitle: "We'll email you a 6-digit code.",
          children: [
            RoundedTextField(
              hintText: 'Email',
              prefixIcon: CupertinoIcons.mail,
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.send,
              autofillHints: const [AutofillHints.email],
              onSubmitted: (_) => _sendCode(),
              validator: Validators.validateEmail,
              spaceBelow: 110.h,
            ),
            SizedBox(height: 24.h),
            AuroraButton(label: 'Send code', onPressed: _sendCode),
          ],
        ),
      ),
    );
  }
}
