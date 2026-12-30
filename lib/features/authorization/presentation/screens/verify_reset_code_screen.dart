import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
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
import 'package:wisefox/features/authorization/presentation/widgets/rounded_text_field.dart';

/// Step 2 of a password reset: the 6-digit code from the email plus the new
/// password, entered twice.
///
/// It never navigates on success: saving the password sends
/// [RecoveryFinished] and the session gate opens the app. Leaving before the
/// password is saved sends [RecoveryAbandoned], which signs the recovery
/// session out, so the user stays signed out.
class VerifyResetCodeScreen extends StatefulWidget {
  /// Where the code was sent.
  final String email;

  /// How long "Resend code" stays disabled after a code was sent.
  final Duration resendCooldown;

  static const Duration defaultResendCooldown = Duration(seconds: 30);
  static const int codeLength = 6;

  const VerifyResetCodeScreen({
    super.key,
    required this.email,
    this.resendCooldown = defaultResendCooldown,
  });

  static CupertinoPageRoute<void> route({required String email}) =>
      CupertinoPageRoute<void>(
        builder: (_) => VerifyResetCodeScreen(email: email),
      );

  static String? validateCode(String? value) {
    final code = value?.trim() ?? '';
    if (code.isEmpty) return 'Enter the code from the email';
    if (!RegExp('^\\d{$codeLength}\$').hasMatch(code)) {
      return 'The code has $codeLength digits';
    }
    return null;
  }

  @override
  State<VerifyResetCodeScreen> createState() => _VerifyResetCodeScreenState();
}

class _VerifyResetCodeScreenState extends State<VerifyResetCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  late final SessionBloc _sessionBloc;

  /// True while a resend sent from this screen is in flight.
  bool _resending = false;

  Timer? _cooldownTimer;
  int _cooldownLeft = 0;

  @override
  void initState() {
    super.initState();
    _sessionBloc = context.read<SessionBloc>();
    // A code was just sent to get here.
    _startCooldown();
  }

  @override
  void dispose() {
    // Leaving mid-reset abandons recovery; a no-op unless a code was
    // verified and the password not yet saved (RecoveryFinished came first).
    _sessionBloc.add(const RecoveryAbandoned());
    _cooldownTimer?.cancel();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    _cooldownLeft = widget.resendCooldown.inSeconds;
    if (_cooldownLeft <= 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _cooldownLeft--);
      if (_cooldownLeft <= 0) timer.cancel();
    });
  }

  void _stopCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownLeft = 0);
  }

  void _resend() {
    if (_cooldownLeft > 0 || _resending) return;
    setState(() {
      _resending = true;
      _startCooldown();
    });
    context.read<AuthBloc>().add(PasswordResetRequested(email: widget.email));
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      RecoveryCodeSubmitted(
        email: widget.email,
        code: _codeController.text.trim(),
        newPassword: _passwordController.text,
      ),
    );
  }

  bool _listenWhen(AuthState previous, AuthState current) {
    bool mine(AuthOperation? op) =>
        op == AuthOperation.resetPassword ||
        (_resending && op == AuthOperation.requestPasswordReset);
    return (mine(current.pending) && previous.pending != current.pending) ||
        (AuthState.actionChanged(previous, current) &&
            mine(current.action!.operation));
  }

  void _onAuthState(BuildContext context, AuthState state) {
    if (state.pending != null) {
      DialogHelpers.showLoading(
        context,
        state.pending == AuthOperation.resetPassword
            ? 'Resetting Password'
            : 'Sending Code',
      );
      return;
    }
    final action = state.action;
    if (action == null) return;
    switch (action.operation) {
      case AuthOperation.requestPasswordReset:
        setState(() => _resending = false);
        if (action.isFailure) {
          _stopCooldown();
          DialogHelpers.showError(context, action.message);
        } else {
          DialogHelpers.closeDialog(context);
          _codeController.clear();
          DialogHelpers.showToast(context, action.message);
        }
      case AuthOperation.resetPassword:
        if (action.isFailure) {
          DialogHelpers.showError(context, action.message);
        } else {
          DialogHelpers.closeDialog(context);
          _sessionBloc.add(const RecoveryFinished());
        }
      default:
        break;
    }
  }

  String get _resendLabel {
    if (_resending) return 'Sending…';
    if (_cooldownLeft <= 0) return 'Resend code';
    final m = _cooldownLeft ~/ 60;
    final s = (_cooldownLeft % 60).toString().padLeft(2, '0');
    return 'Resend code in $m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final canResend = _cooldownLeft <= 0 && !_resending;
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
                        'Enter Code',
                        style: TextStyle(
                          color: AppColors.offWhite,
                          fontSize: 30.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 20.h),
                      Text(
                        'Enter the 6-digit code we sent to\n${widget.email} and choose a new password.',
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
                                  key: const ValueKey('reset-code-field'),
                                  hintText: 'Code',
                                  prefixIcon: CupertinoIcons.number,
                                  controller: _codeController,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(
                                      VerifyResetCodeScreen.codeLength,
                                    ),
                                  ],
                                  autofillHints: const [
                                    AutofillHints.oneTimeCode,
                                  ],
                                  validator: VerifyResetCodeScreen.validateCode,
                                ),
                                SizedBox(height: 20.h),
                                RoundedTextField(
                                  hintText: 'New Password',
                                  icon: AppAssets.lock,
                                  controller: _passwordController,
                                  obscureText: true,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [
                                    AutofillHints.newPassword,
                                  ],
                                  validator: Validators.validatePassword,
                                ),
                                SizedBox(height: 20.h),
                                RoundedTextField(
                                  hintText: 'Confirm Password',
                                  icon: AppAssets.lock,
                                  controller: _confirmPasswordController,
                                  obscureText: true,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [
                                    AutofillHints.newPassword,
                                  ],
                                  onSubmitted: (_) => _submit(),
                                  validator:
                                      (value) =>
                                          Validators.validateConfirmPassword(
                                            value,
                                            _passwordController.text,
                                          ),
                                ),
                                SizedBox(height: 25.h),
                                RoundedGradientButton(
                                  title: 'Reset Password',
                                  onPressed: _submit,
                                ),
                                SizedBox(height: 10.h),
                                Center(
                                  child: CupertinoButton(
                                    key: const ValueKey('resend-code'),
                                    onPressed: canResend ? _resend : null,
                                    child: Text(
                                      _resendLabel,
                                      style: TextStyle(
                                        color:
                                            canResend
                                                ? AppColors.lightGreen
                                                : AppColors.offWhite.withValues(
                                                  alpha: 0.6,
                                                ),
                                        fontSize: 14.sp,
                                      ),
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
