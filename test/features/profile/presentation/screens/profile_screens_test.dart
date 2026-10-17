import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/features/profile/presentation/widgets/profile_feedback_listener.dart';

import '../../../../helpers/pump_app.dart';

class MockProfileBloc extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

void main() {
  const profile = ProfileEntity(
    id: 'u1',
    email: 'a@b.com',
    firstName: 'Ada',
    lastName: 'Lovelace',
  );
  const ready = ProfileState(status: ProfileStatus.ready, profile: profile);

  late MockProfileBloc bloc;

  setUpAll(() => registerFallbackValue(const ProfileRefreshed()));

  setUp(() => bloc = MockProfileBloc());

  // The screens are laid out for a phone (393x873 design size).
  void usePhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1179, 2619);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  List<BlocProvider> providers() => [
    BlocProvider<ProfileBloc>.value(value: bloc),
  ];

  testWidgets('ProfileScreen shows a spinner, not a blank, before data', (
    tester,
  ) async {
    usePhoneSize(tester);
    when(() => bloc.state).thenReturn(const ProfileState());
    await tester.pumpApp(const ProfileScreen(), blocs: providers());
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    verifyNever(() => bloc.add(any()));
  });

  testWidgets('ProfileScreen renders the profile while a mutation runs', (
    tester,
  ) async {
    usePhoneSize(tester);
    when(() => bloc.state).thenReturn(
      ready.copyWith(
        action: const ProfileAction(
          id: 1,
          kind: ProfileActionKind.pending,
          operation: ProfileOperation.changeCurrency,
          message: '',
        ),
      ),
    );
    await tester.pumpApp(const ProfileScreen(), blocs: providers());
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('ProfileScreen shows an inline retry on load failure', (
    tester,
  ) async {
    usePhoneSize(tester);
    when(() => bloc.state).thenReturn(
      const ProfileState(status: ProfileStatus.failure, loadError: 'Offline'),
    );
    await tester.pumpApp(const ProfileScreen(), blocs: providers());
    expect(find.text('Offline'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    verify(() => bloc.add(const ProfileRefreshed())).called(1);
  });

  testWidgets('EditProfile prefills, submits twice, and closes on success', (
    tester,
  ) async {
    usePhoneSize(tester);
    final controller = StreamController<ProfileState>.broadcast();
    addTearDown(controller.close);
    whenListen(bloc, controller.stream, initialState: ready);

    await tester.pumpApp(
      ProfileFeedbackListener(
        child: Builder(
          builder:
              (context) => CupertinoButton(
                child: const Text('open'),
                onPressed:
                    () => Navigator.of(context).push(
                      CupertinoPageRoute(
                        builder: (_) => const EditProfileScreen(),
                      ),
                    ),
              ),
        ),
      ),
      blocs: providers(),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final fields = find.byType(CupertinoTextField);
    expect(find.text('Ada'), findsWidgets);
    expect(find.text('Lovelace'), findsWidgets);

    await tester.enterText(fields.at(0), 'Grace');
    await tester.tap(find.text('Update'));
    await tester.enterText(fields.at(1), 'Hopper');
    await tester.tap(find.text('Update'));
    verify(
      () => bloc.add(
        const ProfileUpdated(firstName: 'Grace', lastName: 'Lovelace'),
      ),
    ).called(1);
    verify(
      () => bloc.add(
        const ProfileUpdated(firstName: 'Grace', lastName: 'Hopper'),
      ),
    ).called(1);

    controller.add(
      ready.copyWith(
        action: const ProfileAction(
          id: 7,
          kind: ProfileActionKind.success,
          operation: ProfileOperation.updateProfile,
          message: 'Profile updated successfully.',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EditProfileScreen), findsNothing);
    expect(find.text('Profile updated successfully.'), findsOneWidget);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('EditProfile stays open on another screen\'s success', (
    tester,
  ) async {
    usePhoneSize(tester);
    final controller = StreamController<ProfileState>.broadcast();
    addTearDown(controller.close);
    whenListen(bloc, controller.stream, initialState: ready);
    await tester.pumpApp(const EditProfileScreen(), blocs: providers());

    controller.add(
      ready.copyWith(
        action: const ProfileAction(
          id: 3,
          kind: ProfileActionKind.success,
          operation: ProfileOperation.changeCurrency,
          message: 'Currency updated.',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EditProfileScreen), findsOneWidget);
  });
}
