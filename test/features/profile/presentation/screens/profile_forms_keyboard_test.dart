import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/change_password_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';

import '../../../../helpers/pump_app.dart';

class _MockProfileBloc extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

/// Edit Profile, Change Password and Delete Account, pushed inside a tab on
/// a small phone (360x640), with the keyboard open: the header art makes
/// way, so the first field stays fully above the keyboard.
void main() {
  late _MockProfileBloc bloc;

  setUp(() {
    bloc = _MockProfileBloc();
    whenListen(
      bloc,
      const Stream<ProfileState>.empty(),
      initialState: const ProfileState(
        status: ProfileStatus.ready,
        profile: ProfileEntity(id: 'u1', firstName: 'Demo', lastName: 'Fox'),
      ),
    );
  });

  Future<void> pump(WidgetTester tester, Widget screen, {double? keyboard}) {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    if (keyboard != null) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
    }
    addTearDown(tester.view.reset);
    // Inside a tab, like the app: the tab scaffold takes the keyboard out
    // of MediaQuery.viewInsets.
    return tester.pumpApp(
      CupertinoTabScaffold(
        tabBar: CupertinoTabBar(
          items: const [
            BottomNavigationBarItem(icon: Icon(CupertinoIcons.home)),
            BottomNavigationBarItem(icon: Icon(CupertinoIcons.star)),
          ],
        ),
        tabBuilder:
            (context, index) => CupertinoTabView(builder: (_) => screen),
      ),
      blocs: [BlocProvider<ProfileBloc>.value(value: bloc)],
    );
  }

  /// The top of the keyboard, in logical pixels.
  const keyboard = 300.0;
  const keyboardTop = 640 - keyboard;

  testWidgets('Edit Profile drops the avatar while the keyboard is open', (
    tester,
  ) async {
    await pump(tester, const EditProfileScreen());
    await tester.pumpAndSettle();
    expect(find.byType(UserAvatar), findsOneWidget);

    await pump(tester, const EditProfileScreen(), keyboard: keyboard);
    await tester.pumpAndSettle();
    expect(find.byType(UserAvatar), findsNothing);
    final field = tester.getRect(find.byType(CupertinoTextField).first);
    expect(field.bottom, lessThanOrEqualTo(keyboardTop));
  });

  testWidgets('Change Password drops its picture while the keyboard is open', (
    tester,
  ) async {
    // The picture is the fox on the snow.
    await pump(tester, const ChangePasswordScreen());
    await tester.pumpAndSettle();
    expect(find.byType(SvgPicture), findsOneWidget);

    await pump(tester, const ChangePasswordScreen(), keyboard: keyboard);
    await tester.pumpAndSettle();
    expect(find.byType(SvgPicture), findsNothing);
    expect(find.byType(Image), findsNothing);
    final field = tester.getRect(find.byType(CupertinoTextField).first);
    expect(field.bottom, lessThanOrEqualTo(keyboardTop));
  });

  testWidgets('the last field and the button can be reached above the '
      'keyboard', (tester) async {
    await pump(tester, const ChangePasswordScreen(), keyboard: keyboard);
    await tester.pumpAndSettle();
    for (final target in [
      find.byType(CupertinoTextField).last,
      find.widgetWithText(AuroraButton, 'Change password'),
    ]) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      expect(tester.getRect(target).bottom, lessThanOrEqualTo(keyboardTop));
    }
  });

  testWidgets('Delete Account keeps its field and button above the keyboard', (
    tester,
  ) async {
    await pump(tester, const DeleteAccountScreen());
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('delete-confirm-field'));
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pump();
    await pump(tester, const DeleteAccountScreen(), keyboard: keyboard);
    await tester.pumpAndSettle();
    expect(tester.getRect(field).bottom, lessThanOrEqualTo(keyboardTop));
    expect(
      tester
          .getRect(find.byKey(const ValueKey('delete-account-confirm')))
          .bottom,
      lessThanOrEqualTo(keyboardTop),
    );
  });
}
