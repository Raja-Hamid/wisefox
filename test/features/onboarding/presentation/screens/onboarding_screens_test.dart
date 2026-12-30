import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/screens/sign_in_screen.dart';
import 'package:wisefox/features/onboarding/data/onboarding_store.dart';
import 'package:wisefox/features/onboarding/presentation/screens/onboarding_screens.dart';
import 'package:wisefox/features/onboarding/presentation/screens/splash_screen.dart';

import '../../../../helpers/pump_app.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState>
    implements AuthBloc {}

void main() {
  late _MockAuthBloc auth;
  late InMemoryOnboardingStore store;

  setUp(() {
    auth = _MockAuthBloc();
    whenListen(
      auth,
      const Stream<AuthState>.empty(),
      initialState: const AuthState(),
    );
    store = InMemoryOnboardingStore();
  });

  /// Logical sizes from a small phone (iPhone SE 1st gen) to a tablet.
  const sizes = <String, Size>{
    'small phone': Size(320, 568),
    'design phone': Size(393, 873),
    'tablet': Size(1024, 1366),
  };

  Future<void> pumpAt(WidgetTester tester, Size size, Widget screen) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpApp(
      screen,
      blocs: [BlocProvider<AuthBloc>.value(value: auth)],
    );
    await tester.pump();
  }

  group('OnboardingScreens', () {
    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('every page lays out without overflow on a $name', (
        tester,
      ) async {
        await pumpAt(tester, size, OnboardingScreens(store: store));
        for (var i = 0; i < OnboardingScreens.pages.length; i++) {
          expect(tester.takeException(), isNull, reason: 'page $i');
          expect(find.text(OnboardingScreens.pages[i].title), findsOneWidget);
          final image = tester.getSize(find.byType(Image));
          expect(image.width, lessThanOrEqualTo(size.width));
          expect(image.height, lessThan(size.height));
          if (i < OnboardingScreens.pages.length - 1) {
            await tester.tap(find.byKey(const ValueKey('onboarding-next')));
            await tester.pumpAndSettle();
          }
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the arrow pages through, then finishes to Sign In', (
      tester,
    ) async {
      await pumpAt(
        tester,
        sizes['design phone']!,
        OnboardingScreens(store: store),
      );
      final next = find.byKey(const ValueKey('onboarding-next'));
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text(OnboardingScreens.pages[1].title), findsOneWidget);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(store.seen, isFalse);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(store.seen, isTrue);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(OnboardingScreens), findsNothing);
    });

    testWidgets('Skip marks onboarding seen and opens Sign In', (tester) async {
      await pumpAt(
        tester,
        sizes['small phone']!,
        OnboardingScreens(store: store),
      );
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(store.seen, isTrue);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SplashScreen', () {
    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('lays out without overflow on a $name', (tester) async {
        await pumpAt(tester, size, const SplashScreen());
        expect(find.text('WiseFox'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
