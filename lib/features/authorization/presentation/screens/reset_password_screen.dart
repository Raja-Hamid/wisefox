import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/validators.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/common/widgets/rounded_gradient_button.dart';
import 'package:wisefox/features/authorization/presentation/screens/verify_reset_code_screen.dart';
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
      DialogHelpers.showLoading(context, 'Sending Code');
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
      child: CupertinoPageScaffold(
        child: BackgroundGradient(
          child: SafeArea(
            child: Stack(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(30.w, 40.h, 30.w, 20.h),
                  child: Column(
                    children: [
                      Text(
                        'Reset Password',
                        style: TextStyle(
                          color: AppColors.offWhite,
                          fontSize: 30.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 20.h),
                      Text(
                        'Enter your email address and we’ll send\nyou a code to reset your password.',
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
                          child: ListView(
                            children: [
                              RoundedTextField(
                                hintText: 'Email',
                                icon: AppAssets.email,
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.send,
                                autofillHints: const [AutofillHints.email],
                                onSubmitted: (_) => _sendCode(),
                                validator: Validators.validateEmail,
                              ),
                              SizedBox(height: 25.h),
                              RoundedGradientButton(
                                title: 'Send Code',
                                onPressed: _sendCode,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Same as the system back gesture: leaving abandons the
                // reset (see dispose).
                Positioned(
                  top: 0,
                  left: 0,
                  child: BackChevronButton(padding: EdgeInsets.all(10.r)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
