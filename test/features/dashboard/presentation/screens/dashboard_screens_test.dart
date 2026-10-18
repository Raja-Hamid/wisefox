import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show LinearProgressIndicator;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/entities/user_entity.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart';
import 'package:wisefox/features/dashboard/presentation/screens/savings_screen.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/dashboard_feedback_listener.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_card.dart';

import '../../../../helpers/pump_app.dart';

class MockDashboardBloc extends MockBloc<DashboardEvent, DashboardState>
    implements DashboardBloc {}

/// Runs [body] while ignoring RenderFlex overflow reports. The test font is
/// wider than the real one and Home's ExpenseChart placeholder (Phase 5)
/// has a fixed-width row.
Future<void> ignoringOverflow(Future<void> Function() body) async {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = original;
  }
}

void main() {
  late MockDashboardBloc bloc;

  setUpAll(() => registerFallbackValue(const DashboardRefreshed()));
  setUp(() => bloc = MockDashboardBloc());

  Future<void> pump(WidgetTester tester, Widget child) {
    // A phone-sized surface (the design size), not the 800x600 default.
    tester.view.physicalSize = const Size(393 * 3, 873 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    return tester.pumpApp(
      child,
      blocs: [BlocProvider<DashboardBloc>.value(value: bloc)],
    );
  }

  group('HomeScreen', () {
    testWidgets('does not fetch on its own and shows an inline spinner', (
      tester,
    ) async {
      when(
        () => bloc.state,
      ).thenReturn(const DashboardState(status: DashboardStatus.loading));
      await pump(tester, const HomeScreen());
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('a failed first fetch shows Retry, which refreshes', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(
        const DashboardState(
          status: DashboardStatus.failure,
          loadError: 'Offline',
        ),
      );
      await pump(tester, const HomeScreen());
      expect(find.text('Offline'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const DashboardRefreshed())).called(1);
    });

    testWidgets('renders with an empty name without crashing', (tester) async {
      when(() => bloc.state).thenReturn(
        const DashboardState(
          status: DashboardStatus.ready,
          user: UserEntity(id: 'u-1'),
        ),
      );
      await ignoringOverflow(() async {
        await pump(tester, const HomeScreen());
        expect(find.text('?'), findsOneWidget);
        expect(find.text('Welcome'), findsOneWidget);
        expect(find.text('Total Balance'), findsOneWidget);
      });
    });
  });

  group('SavingsScreen', () {
    testWidgets('lists savings from the state with the total saved', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(
        DashboardState(
          status: DashboardStatus.ready,
          user: const UserEntity(id: 'u-1', firstName: 'Demo'),
          savings: [
            SavingEntity(
              id: 'g-1',
              category: SavingsCategory.vehicle,
              description: 'Car fund',
              totalAmount: 5000,
              savedAmount: 1250,
              deadline: DateTime(2027, 6, 1),
            ),
          ],
        ),
      );
      await pump(tester, const SavingsScreen());
      expect(find.text('Car fund'), findsOneWidget);
      // Header total and the card's saved amount, both formatted.
      expect(find.text('Rs. 1,250'), findsNWidgets(2));
      expect(find.text('Rs. 5,000'), findsOneWidget);
      expect(find.textContaining('Due 1 Jun 2027'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.descendant(
          of: find.byType(SavingsCard),
          matching: find.byType(LinearProgressIndicator),
        ),
      );
      expect(bar.value, 0.25);
    });

    testWidgets(
      'a goal with a zero total shows an empty bar, in the user currency',
      (tester) async {
        when(() => bloc.state).thenReturn(
          DashboardState(
            status: DashboardStatus.ready,
            user: const UserEntity(id: 'u-1', currency: 'USD'),
            savings: [
              SavingEntity(
                id: 'g-1',
                category: SavingsCategory.education,
                description: 'Course',
                totalAmount: 0,
                savedAmount: 0,
                deadline: DateTime(2027, 1, 15),
              ),
            ],
          ),
        );
        await pump(tester, const SavingsScreen());
        final bar = tester.widget<LinearProgressIndicator>(
          find.descendant(
            of: find.byType(SavingsCard),
            matching: find.byType(LinearProgressIndicator),
          ),
        );
        expect(bar.value, 0);
        expect(find.text('\$0'), findsNWidgets(3));
        expect(find.byIcon(CupertinoIcons.book), findsOneWidget);
      },
    );

    testWidgets('a failed first fetch shows the shared Retry', (tester) async {
      when(() => bloc.state).thenReturn(
        const DashboardState(
          status: DashboardStatus.failure,
          loadError: 'Offline',
        ),
      );
      await pump(tester, const SavingsScreen());
      expect(find.byType(ErrorRetry), findsOneWidget);
      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const DashboardRefreshed())).called(1);
    });
  });

  group('DashboardFeedbackListener', () {
    testWidgets('shows loading, then the result, once per action id', (
      tester,
    ) async {
      final controller = StreamController<DashboardState>();
      addTearDown(controller.close);
      const ready = DashboardState(status: DashboardStatus.ready);
      whenListen(bloc, controller.stream, initialState: ready);

      await pump(
        tester,
        const DashboardFeedbackListener(
          child: CupertinoPageScaffold(child: SizedBox()),
        ),
      );

      controller.add(
        ready.copyWith(
          action:
              () => const DashboardAction(
                id: 1,
                kind: DashboardActionKind.pending,
                scope: DashboardActionScope.saving,
                message: 'Adding saving',
              ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Adding saving'), findsOneWidget);

      controller.add(
        ready.copyWith(
          action:
              () => const DashboardAction(
                id: 2,
                kind: DashboardActionKind.failed,
                scope: DashboardActionScope.saving,
                message: 'Some values are invalid',
              ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Adding saving'), findsNothing);
      expect(find.text('Some values are invalid'), findsOneWidget);
    });
  });
}
