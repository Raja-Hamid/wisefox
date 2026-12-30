import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/profile/data/datasources/avatar_image_source.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';
import 'package:wisefox/features/profile/presentation/utils/avatar_url.dart';
import 'package:wisefox/features/profile/presentation/widgets/profile_feedback_listener.dart';

import '../../../../helpers/pump_app.dart';

class MockProfileBloc extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

class MockProfileRepository extends Mock implements ProfileRepository {}

/// Returns [result] (or throws [error]) and records every requested source.
/// [lost] (or [lostError]) is what an Android restart left behind.
class FakeAvatarImageSource implements AvatarImageSource {
  final PickedAvatar? result;
  final Object? error;
  final PickedAvatar? lost;
  final Object? lostError;
  final requested = <AvatarSourceKind>[];

  FakeAvatarImageSource({this.result, this.error, this.lost, this.lostError});

  @override
  Future<PickedAvatar?> pick(AvatarSourceKind kind) async {
    requested.add(kind);
    if (error != null) throw error!;
    return result;
  }

  @override
  Future<PickedAvatar?> retrieveLost() async {
    if (lostError != null) throw lostError!;
    return lost;
  }
}

/// Resolves with [future], so a test can act while the picker is "open".
class _DeferredAvatarImageSource implements AvatarImageSource {
  final Future<PickedAvatar?> future;

  _DeferredAvatarImageSource(this.future);

  @override
  Future<PickedAvatar?> pick(AvatarSourceKind kind) => future;

  @override
  Future<PickedAvatar?> retrieveLost() async => null;
}

final _pngBytes = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0, //
]);

ProfileAction _action(
  int id,
  ProfileActionKind kind,
  ProfileOperation operation, [
  String message = '',
]) => ProfileAction(id: id, kind: kind, operation: operation, message: message);

void main() {
  const profile = ProfileEntity(
    id: 'u1',
    email: 'a@b.com',
    firstName: 'Ada',
    lastName: 'Lovelace',
  );
  final withPhoto = profile.copyWith(
    avatarPath: 'u1/avatar.jpg',
    updatedAt: DateTime.utc(2026, 10, 18, 12),
  );
  const ready = ProfileState(status: ProfileStatus.ready, profile: profile);

  late MockProfileBloc bloc;

  setUpAll(() => registerFallbackValue(const ProfileRefreshed()));

  setUp(() {
    bloc = MockProfileBloc();
    when(() => bloc.isClosed).thenReturn(false);
  });

  void usePhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1179, 2619);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  List<BlocProvider> providers() => [
    BlocProvider<ProfileBloc>.value(value: bloc),
  ];

  final camera = find.byKey(const ValueKey('edit-profile-photo'));
  final spinner = find.byKey(const ValueKey('edit-profile-photo-uploading'));

  Future<void> openSheet(WidgetTester tester, AvatarImageSource source) async {
    await tester.pumpApp(
      EditProfileScreen(imageSource: source),
      blocs: providers(),
    );
    await tester.tap(camera);
    await tester.pumpAndSettle();
  }

  group('photo action sheet', () {
    testWidgets('offers camera and library, but no Remove without a photo', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await openSheet(tester, FakeAvatarImageSource());

      expect(find.byType(CupertinoActionSheet), findsOneWidget);
      expect(find.text(EditProfileScreen.photoSheetTitle), findsOneWidget);
      expect(find.text(EditProfileScreen.takePhotoLabel), findsOneWidget);
      expect(
        find.text(EditProfileScreen.chooseFromLibraryLabel),
        findsOneWidget,
      );
      expect(find.text(EditProfileScreen.removePhotoLabel), findsNothing);
      expect(find.text('Cancel'), findsOneWidget);
      // The old "coming soon" stub is gone.
      expect(find.textContaining('coming soon'), findsNothing);
    });

    testWidgets('Cancel closes the sheet and does nothing', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      final source = FakeAvatarImageSource();
      await openSheet(tester, source);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActionSheet), findsNothing);
      expect(source.requested, isEmpty);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('Choose from library uploads the picked image', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      final source = FakeAvatarImageSource(
        result: PickedAvatar(bytes: _pngBytes, contentType: 'image/png'),
      );
      await openSheet(tester, source);

      await tester.tap(find.text(EditProfileScreen.chooseFromLibraryLabel));
      await tester.pumpAndSettle();
      expect(source.requested, [AvatarSourceKind.gallery]);
      verify(
        () =>
            bloc.add(AvatarChanged(bytes: _pngBytes, contentType: 'image/png')),
      ).called(1);
    });

    testWidgets('Take photo asks the camera', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      final source = FakeAvatarImageSource(
        result: PickedAvatar(bytes: _pngBytes, contentType: 'image/jpeg'),
      );
      await openSheet(tester, source);

      await tester.tap(find.text(EditProfileScreen.takePhotoLabel));
      await tester.pumpAndSettle();
      expect(source.requested, [AvatarSourceKind.camera]);
      verify(
        () => bloc.add(
          AvatarChanged(bytes: _pngBytes, contentType: 'image/jpeg'),
        ),
      ).called(1);
    });

    testWidgets('a cancelled pick sends nothing', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      final source = FakeAvatarImageSource();
      await openSheet(tester, source);

      await tester.tap(find.text(EditProfileScreen.chooseFromLibraryLabel));
      await tester.pumpAndSettle();
      expect(source.requested, [AvatarSourceKind.gallery]);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('a denied camera shows an error and sends nothing', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      final source = FakeAvatarImageSource(
        error: PlatformException(code: 'camera_access_denied'),
      );
      await openSheet(tester, source);

      await tester.tap(find.text(EditProfileScreen.takePhotoLabel));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Allow WiseFox to use the camera in Settings, then try again.',
        ),
        findsOneWidget,
      );
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('Remove photo is offered with a photo and removes it', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready.copyWith(profile: withPhoto));
      final source = FakeAvatarImageSource();
      await openSheet(tester, source);

      expect(find.text(EditProfileScreen.removePhotoLabel), findsOneWidget);
      await tester.tap(find.text(EditProfileScreen.removePhotoLabel));
      await tester.pumpAndSettle();
      expect(source.requested, isEmpty);
      verify(() => bloc.add(const AvatarRemoved())).called(1);
    });
  });

  group('photo lost to an Android restart', () {
    testWidgets('is uploaded when the screen opens', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      await tester.pumpApp(
        EditProfileScreen(
          imageSource: FakeAvatarImageSource(
            lost: PickedAvatar(bytes: _pngBytes, contentType: 'image/png'),
          ),
        ),
        blocs: providers(),
      );
      await tester.pumpAndSettle();
      verify(
        () =>
            bloc.add(AvatarChanged(bytes: _pngBytes, contentType: 'image/png')),
      ).called(1);
    });

    testWidgets('nothing to recover, or a failed read, sends nothing', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      for (final source in [
        FakeAvatarImageSource(),
        FakeAvatarImageSource(lostError: PlatformException(code: 'x')),
      ]) {
        await tester.pumpApp(
          EditProfileScreen(key: UniqueKey(), imageSource: source),
          blocs: providers(),
        );
        await tester.pumpAndSettle();
      }
      verifyNever(() => bloc.add(any()));
      expect(find.byType(CupertinoAlertDialog), findsNothing);
    });

    testWidgets('is dropped once the session ended', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready);
      when(() => bloc.isClosed).thenReturn(true);
      await tester.pumpApp(
        EditProfileScreen(
          imageSource: FakeAvatarImageSource(
            lost: PickedAvatar(bytes: _pngBytes, contentType: 'image/png'),
          ),
        ),
        blocs: providers(),
      );
      await tester.pumpAndSettle();
      verifyNever(() => bloc.add(any()));
    });
  });

  testWidgets('a pick that returns after the session ended sends nothing', (
    tester,
  ) async {
    // The gate closes the shell's ProfileBloc while the picker is open, e.g.
    // when a token refresh fails on return to the app.
    usePhoneSize(tester);
    when(() => bloc.state).thenReturn(ready);
    final picked = Completer<PickedAvatar?>();
    final source = _DeferredAvatarImageSource(picked.future);
    await openSheet(tester, source);

    await tester.tap(find.text(EditProfileScreen.chooseFromLibraryLabel));
    await tester.pumpAndSettle();
    when(() => bloc.isClosed).thenReturn(true);
    when(
      () => bloc.add(any()),
    ).thenThrow(StateError('Cannot add new events after calling close'));
    picked.complete(PickedAvatar(bytes: _pngBytes, contentType: 'image/png'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    verifyNever(() => bloc.add(any()));
  });

  test('pickErrorMessage', () {
    expect(
      EditProfileScreen.pickErrorMessage(
        PlatformException(code: 'photo_access_denied'),
        AvatarSourceKind.gallery,
      ),
      'Allow WiseFox to use your photos in Settings, then try again.',
    );
    expect(
      EditProfileScreen.pickErrorMessage(
        Exception('boom'),
        AvatarSourceKind.camera,
      ),
      "Couldn't open the camera. Please try again.",
    );
  });

  group('upload spinner', () {
    for (final operation in [
      ProfileOperation.changeAvatar,
      ProfileOperation.removeAvatar,
    ]) {
      testWidgets('covers the avatar and disables the camera ($operation)', (
        tester,
      ) async {
        usePhoneSize(tester);
        when(() => bloc.state).thenReturn(
          ready.copyWith(
            action: _action(1, ProfileActionKind.pending, operation),
          ),
        );
        await tester.pumpApp(
          EditProfileScreen(imageSource: FakeAvatarImageSource()),
          blocs: providers(),
        );
        expect(spinner, findsOneWidget);
        expect(
          find.descendant(
            of: spinner,
            matching: find.byType(CupertinoActivityIndicator),
          ),
          findsOneWidget,
        );

        await tester.tap(camera);
        await tester.pump();
        expect(find.byType(CupertinoActionSheet), findsNothing);
      });
    }

    testWidgets('appears with pending and goes away with the result', (
      tester,
    ) async {
      usePhoneSize(tester);
      final controller = StreamController<ProfileState>.broadcast();
      addTearDown(controller.close);
      whenListen(bloc, controller.stream, initialState: ready);
      await tester.pumpApp(
        EditProfileScreen(imageSource: FakeAvatarImageSource()),
        blocs: providers(),
      );
      expect(spinner, findsNothing);

      controller.add(
        ready.copyWith(
          action: _action(
            1,
            ProfileActionKind.pending,
            ProfileOperation.changeAvatar,
          ),
        ),
      );
      await tester.pump();
      expect(spinner, findsOneWidget);

      controller.add(
        ready.copyWith(
          profile: withPhoto,
          action: _action(
            2,
            ProfileActionKind.success,
            ProfileOperation.changeAvatar,
            'Profile photo updated.',
          ),
        ),
      );
      await tester.pump();
      expect(spinner, findsNothing);
    });

    testWidgets('is not shown for other changes', (tester) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(
        ready.copyWith(
          action: _action(
            1,
            ProfileActionKind.pending,
            ProfileOperation.updateProfile,
          ),
        ),
      );
      await tester.pumpApp(
        EditProfileScreen(imageSource: FakeAvatarImageSource()),
        blocs: providers(),
      );
      expect(spinner, findsNothing);
    });
  });

  group('ProfileFeedbackListener for photo changes', () {
    testWidgets('no loading dialog; success is a toast; failure a dialog', (
      tester,
    ) async {
      usePhoneSize(tester);
      final controller = StreamController<ProfileState>.broadcast();
      addTearDown(controller.close);
      whenListen(bloc, controller.stream, initialState: ready);
      await tester.pumpApp(
        const ProfileFeedbackListener(child: SizedBox()),
        blocs: providers(),
      );

      controller.add(
        ready.copyWith(
          action: _action(
            1,
            ProfileActionKind.pending,
            ProfileOperation.changeAvatar,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Uploading photo'), findsNothing);
      expect(find.byType(CupertinoAlertDialog), findsNothing);

      controller.add(
        ready.copyWith(
          action: _action(
            2,
            ProfileActionKind.success,
            ProfileOperation.changeAvatar,
            'Profile photo updated.',
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Profile photo updated.'), findsOneWidget);
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      controller.add(
        ready.copyWith(
          action: _action(
            3,
            ProfileActionKind.failure,
            ProfileOperation.removeAvatar,
            'Could not remove it',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not remove it'), findsOneWidget);
    });
  });

  group('avatar URL', () {
    late MockProfileRepository repository;

    setUp(() async {
      await di.reset();
      repository = MockProfileRepository();
      when(
        () => repository.avatarPublicUrl(any(), version: any(named: 'version')),
      ).thenAnswer(
        (call) =>
            'https://x.test/${call.positionalArguments.first}'
            '${call.namedArguments[#version] == null ? '' : '?v=${call.namedArguments[#version]}'}',
      );
      di.registerSingleton<ProfileRepository>(repository);
    });

    tearDown(() => di.reset());

    test('is the plain public URL of the path, and null without a photo', () {
      expect(avatarUrlOf(withPhoto), 'https://x.test/u1/avatar.jpg');
      expect(avatarUrlOf(profile), isNull);
      expect(avatarUrlOf(null), isNull);
    });

    test('does not change when another profile field does', () {
      // updated_at moves on every profile update (name, currency); the URL
      // must not, or the shown photo would reload and flicker.
      final renamed = withPhoto.copyWith(
        firstName: 'Augusta',
        currency: 'USD',
        updatedAt: DateTime.utc(2026, 10, 19),
      );
      expect(avatarUrlOf(renamed), avatarUrlOf(withPhoto));
      // A new photo is a new path, so a new URL.
      expect(
        avatarUrlOf(withPhoto.copyWith(avatarPath: 'u1/avatar-2.jpg')),
        isNot(avatarUrlOf(withPhoto)),
      );
    });

    test('is null when nothing is registered', () async {
      await di.reset();
      expect(avatarUrlOf(withPhoto), isNull);
    });

    testWidgets('Profile and Edit Profile pass it to UserAvatar', (
      tester,
    ) async {
      usePhoneSize(tester);
      when(() => bloc.state).thenReturn(ready.copyWith(profile: withPhoto));
      final expected = avatarUrlOf(withPhoto);

      await tester.pumpApp(const ProfileScreen(), blocs: providers());
      expect(
        tester.widget<UserAvatar>(find.byType(UserAvatar)).avatarUrl,
        expected,
      );

      await tester.pumpApp(
        EditProfileScreen(imageSource: FakeAvatarImageSource()),
        blocs: providers(),
      );
      await tester.pump();
      expect(
        tester.widget<UserAvatar>(find.byType(UserAvatar)).avatarUrl,
        expected,
      );
      // The test HTTP client fails every request, so the initial stays.
      await tester.pumpAndSettle();
      expect(find.text('A'), findsOneWidget);
    });
  });
}
