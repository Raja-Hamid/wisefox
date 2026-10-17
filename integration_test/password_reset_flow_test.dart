// End-to-end password reset on a device against the local Supabase stack:
// Sign In -> Forgot password -> send code -> read the code from Mailpit ->
// VerifyResetCodeScreen -> the gate opens the app -> the new password works.
//
//   flutter test integration_test/password_reset_flow_test.dart -d <device> \
//     --dart-define-from-file=env/local.android.json
//
// Uses the seeded second@wisefox.test and restores its password at the end
// (`supabase db reset` also restores it).
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/config/env.dart';
import 'package:wisefox/features/authorization/presentation/screens/reset_password_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/authorization/presentation/screens/verify_reset_code_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/main.dart' as app;

import 'helpers.dart';

const _email = 'second@wisefox.test';
const _seedPassword = 'password123';
const _newPassword = 'reset-pass-4821';

/// Mailpit on the same host as the API (55321 -> 55324, see config.toml).
String get _mailpit => 'http://${Uri.parse(Env.supabaseUrl).host}:55324/api/v1';

String get _query => Uri.encodeQueryComponent('to:"$_email"');

Future<void> _clearMailbox() =>
    http.delete(Uri.parse('$_mailpit/search?query=$_query'));

/// Polls Mailpit for the recovery code sent to [_email].
Future<String> _recoveryCode() async {
  for (var attempt = 0; attempt < 60; attempt++) {
    final list = jsonDecode(
      (await http.get(Uri.parse('$_mailpit/search?query=$_query'))).body,
    );
    final messages = (list['messages'] as List?) ?? const [];
    if (messages.isNotEmpty) {
      final message = jsonDecode(
        (await http.get(
          Uri.parse('$_mailpit/message/${messages.first['ID']}'),
        )).body,
      );
      final match = RegExp(
        r'^\s*(\d{6})\s*$',
        multiLine: true,
      ).firstMatch(message['Text'] as String);
      if (match != null) return match.group(1)!;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  fail('No recovery email for $_email in Mailpit at $_mailpit');
}

Finder _field(Finder screen, int index) =>
    find.descendant(of: screen, matching: find.byType(EditableText)).at(index);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reset code from Mailpit changes the password', (tester) async {
    // Overflow reports from the ExpenseChart placeholder (Phase 5).
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);

    app.main();
    await pumpUntil(
      tester,
      find.byWidgetPredicate(
        (w) => w is OnboardingScreens || w is SignInScreen || w is HomeScreen,
      ),
    );
    final auth = Supabase.instance.client.auth;
    if (find.byType(HomeScreen).evaluate().isNotEmpty) {
      await auth.signOut();
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    if (find.byType(OnboardingScreens).evaluate().isNotEmpty) {
      await tester.tap(find.text('Skip'));
      await pumpUntil(tester, find.byType(SignInScreen));
    }
    await tester.pump(const Duration(milliseconds: 600));
    await _clearMailbox();

    // Step 1: request the code.
    await tester.tap(find.text('Forgot password?'));
    await pumpUntil(tester, find.byType(ResetPasswordScreen));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.enterText(_field(find.byType(ResetPasswordScreen), 0), _email);
    await tester.testTextInput.receiveAction(TextInputAction.send);

    // Step 2: the code screen opens for that email.
    final verify = find.byType(VerifyResetCodeScreen);
    await pumpUntil(tester, verify);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining(_email), findsOneWidget);

    final code = await _recoveryCode();
    await tester.enterText(_field(verify, 0), code);
    await tester.enterText(_field(verify, 1), _newPassword);
    await tester.enterText(_field(verify, 2), _newPassword);
    await tester.testTextInput.receiveAction(TextInputAction.done);

    // The saved password finishes recovery and the gate opens the app.
    await pumpUntil(
      tester,
      find.byType(HomeScreen),
      timeout: const Duration(seconds: 30),
    );
    // The gate replaced every route (after the transition finishes).
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(VerifyResetCodeScreen), findsNothing);
    expect(auth.currentUser?.email, _email);

    // The new password signs in; then restore the seeded one.
    await auth.signOut();
    await pumpUntil(tester, find.byType(SignInScreen));
    final signedIn = await auth.signInWithPassword(
      email: _email,
      password: _newPassword,
    );
    expect(signedIn.session, isNotNull);
    await auth.updateUser(UserAttributes(password: _seedPassword));
    await auth.signOut();
    await pumpUntil(tester, find.byType(SignInScreen));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(HomeScreen), findsNothing);
    await _clearMailbox();
  });
}
