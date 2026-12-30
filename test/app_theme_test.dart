import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/app.dart';

/// Buttons and navigation bar titles take their font from their own theme
/// styles, not from the body text style, and fall back to the system font.
void main() {
  testWidgets('body, button and navigation bar text use the app font', (
    tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        theme: WiseFoxApp.theme,
        home: CupertinoPageScaffold(
          navigationBar: const CupertinoNavigationBar(middle: Text('Title')),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Body'),
              CupertinoButton(onPressed: () {}, child: const Text('Button')),
              CupertinoButton(
                sizeStyle: CupertinoButtonSize.small,
                onPressed: () {},
                child: const Text('Small'),
              ),
            ],
          ),
        ),
      ),
    );

    for (final label in ['Title', 'Body', 'Button', 'Small']) {
      final text = tester.widget<RichText>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)),
      );
      expect(text.text.style?.fontFamily, 'Plus Jakarta Sans', reason: label);
    }
  });
}
