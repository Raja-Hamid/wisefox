import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
          expect(find.text(OnboardingScreens.pages[i].body), findsOneWidget);
          // The whole fox is on screen, above the text.
          final fox = tester.getRect(find.byType(SvgPicture));
          expect(fox.left, greaterThanOrEqualTo(0));
          expect(fox.top, greaterThanOrEqualTo(0));
          expect(fox.right, lessThanOrEqualTo(size.width));
          expect(
            fox.bottom,
            lessThan(
              tester.getRect(find.text(OnboardingScreens.pages[i].title)).top,
            ),
          );
          if (i < OnboardingScreens.pages.length - 1) {
            await tester.tap(find.byKey(const ValueKey('onboarding-next')));
            await tester.pumpAndSettle();
          }
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      'all text can be reached on a 360x640 phone at text scale 1.6',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await pumpAt(
          tester,
          const Size(360, 640),
          OnboardingScreens(store: store),
        );
        final next = find.byKey(const ValueKey('onboarding-next'));
        for (final page in OnboardingScreens.pages) {
          expect(tester.takeException(), isNull);
          // The test font is wide, so the page may have to scroll here.
          await tester.ensureVisible(find.text(page.body));
          await tester.pump();
          expect(
            tester.getRect(find.text(page.body)).bottom,
            lessThan(tester.getRect(next).top),
          );
          if (page != OnboardingScreens.pages.last) {
            await tester.tap(next);
            await tester.pumpAndSettle();
          }
        }
      },
    );

    testWidgets('the button pages through, then finishes to Sign In', (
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
      expect(find.text('Get started'), findsOneWidget);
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
        // Where the native launch screen draws it, so it doesn't jump.
        final fox = tester.getRect(find.byType(SvgPicture));
        expect(fox.width, closeTo(SplashScreen.foxSize.width, .5));
        expect(fox.height, closeTo(SplashScreen.foxSize.height, .5));
        expect((fox.center - size.center(Offset.zero)).distance, lessThan(.5));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
