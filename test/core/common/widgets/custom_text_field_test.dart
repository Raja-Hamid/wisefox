import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/features/authorization/presentation/widgets/rounded_text_field.dart';

import '../../../helpers/pump_app.dart';

String? _required(String? v) => (v == null || v.isEmpty) ? 'Required' : null;

void main() {
  late GlobalKey<FormState> formKey;
  setUp(() => formKey = GlobalKey<FormState>());

  Future<void> pumpForm(WidgetTester tester, Widget field) => tester.pumpApp(
    CupertinoPageScaffold(
      child: SafeArea(
        child: SingleChildScrollView(child: Form(key: formKey, child: field)),
      ),
    ),
  );

  EditableText editable(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText));

  group('CustomTextField', () {
    testWidgets('a filled field is announced by its title, and the eye '
        'toggle says password', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TextEditingController(text: 'Raja');
      addTearDown(controller.dispose);
      await pumpForm(
        tester,
        Column(
          children: [
            CustomTextField(
              title: 'First Name',
              hintedText: 'Enter your first name',
              controller: controller,
            ),
            const CustomTextField(
              title: 'Password',
              hintedText: 'Password',
              obscureText: true,
              showObscureToggle: true,
            ),
          ],
        ),
      );
      expect(find.bySemanticsLabel('First Name'), findsOneWidget);
      expect(find.bySemanticsLabel('Show password'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('obscure-toggle')));
      await tester.pump();
      expect(find.bySemanticsLabel('Hide password'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('prefilled controller validates without edits', (tester) async {
      final controller = TextEditingController(text: 'Raja');
      addTearDown(controller.dispose);
      String? seen;
      await pumpForm(
        tester,
        CustomTextField(
          title: 'First name',
          hintedText: 'First name',
          controller: controller,
          validator: (v) {
            seen = v;
            return _required(v);
          },
        ),
      );
      expect(formKey.currentState!.validate(), isTrue);
      expect(seen, 'Raja');
    });

    testWidgets('follows programmatic controller changes', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpForm(
        tester,
        CustomTextField(
          title: 'Name',
          hintedText: 'Name',
          controller: controller,
          validator: _required,
        ),
      );
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Required'), findsOneWidget);

      controller.text = 'Fox';
      await tester.pump();
      expect(formKey.currentState!.validate(), isTrue);
      await tester.pump();
      expect(find.text('Required'), findsNothing);

      controller.clear();
      expect(formKey.currentState!.validate(), isFalse);
    });

    testWidgets('typed text reaches the validator', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpForm(
        tester,
        CustomTextField(
          title: 'Name',
          hintedText: 'Name',
          controller: controller,
          validator: _required,
        ),
      );
      await tester.enterText(find.byType(CupertinoTextField), 'abc');
      expect(formKey.currentState!.validate(), isTrue);
    });

    testWidgets('works without a controller', (tester) async {
      await pumpForm(
        tester,
        const CustomTextField(
          title: 'Name',
          hintedText: 'Name',
          validator: _required,
        ),
      );
      expect(formKey.currentState!.validate(), isFalse);
      await tester.enterText(find.byType(CupertinoTextField), 'x');
      expect(formKey.currentState!.validate(), isTrue);
    });

    testWidgets('obscure toggle reveals and hides the text', (tester) async {
      final controller = TextEditingController(text: 'secret123');
      addTearDown(controller.dispose);
      await pumpForm(
        tester,
        CustomTextField(
          title: 'Password',
          hintedText: 'Password',
          controller: controller,
          obscureText: true,
          showObscureToggle: true,
        ),
      );
      expect(editable(tester).obscureText, isTrue);
      expect(find.byIcon(CupertinoIcons.eye_slash), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('obscure-toggle')));
      await tester.pump();
      expect(editable(tester).obscureText, isFalse);
      expect(find.byIcon(CupertinoIcons.eye), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('obscure-toggle')));
      await tester.pump();
      expect(editable(tester).obscureText, isTrue);
    });

    testWidgets('passes input options through', (tester) async {
      await pumpForm(
        tester,
        const CustomTextField(
          title: 'Email',
          hintedText: 'Email',
          prefixIcon: CupertinoIcons.person,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: [AutofillHints.email],
        ),
      );
      final e = editable(tester);
      expect(e.keyboardType, TextInputType.emailAddress);
      expect(e.textInputAction, TextInputAction.next);
      final field = tester.widget<CupertinoTextField>(
        find.byType(CupertinoTextField),
      );
      expect(field.autofillHints, [AutofillHints.email]);
      expect(find.byIcon(CupertinoIcons.person), findsOneWidget);
    });
  });

  group('RoundedTextField', () {
    testWidgets('a filled field keeps its hint as the label', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TextEditingController(text: 'Raja');
      addTearDown(controller.dispose);
      await pumpForm(
        tester,
        RoundedTextField(hintText: 'First Name', controller: controller),
      );
      expect(find.bySemanticsLabel(RegExp('^First Name')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('prefilled controller validates without edits', (tester) async {
      final controller = TextEditingController(text: 'demo@wisefox.test');
      addTearDown(controller.dispose);
      await pumpForm(
        tester,
        RoundedTextField(
          hintText: 'Email',
          controller: controller,
          validator: _required,
        ),
      );
      expect(formKey.currentState!.validate(), isTrue);

      controller.clear();
      expect(formKey.currentState!.validate(), isFalse);
    });

    testWidgets('obscured by default, toggle reveals', (tester) async {
      final controller = TextEditingController(text: 'password123');
      addTearDown(controller.dispose);
      await pumpForm(
        tester,
        RoundedTextField(
          hintText: 'Password',
          controller: controller,
          obscureText: true,
        ),
      );
      expect(editable(tester).obscureText, isTrue);
      await tester.tap(find.byKey(const ValueKey('obscure-toggle')));
      await tester.pump();
      expect(editable(tester).obscureText, isFalse);
    });

    testWidgets('person glyph prefix when no SVG icon', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpForm(
        tester,
        RoundedTextField(
          hintText: 'First Name',
          controller: controller,
          prefixIcon: CupertinoIcons.person,
        ),
      );
      expect(find.byIcon(CupertinoIcons.person), findsOneWidget);
    });
  });
}
