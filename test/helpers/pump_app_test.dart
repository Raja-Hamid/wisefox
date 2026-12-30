import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump_app.dart';

void main() {
  testWidgets('pumpApp renders the widget inside the app shell', (
    tester,
  ) async {
    await tester.pumpApp(const Center(child: Text('WiseFox')));
    expect(find.text('WiseFox'), findsOneWidget);
  });
}
