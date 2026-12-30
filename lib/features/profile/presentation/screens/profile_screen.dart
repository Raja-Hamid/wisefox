import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/common/widgets/glass.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/change_password_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/settings_screen.dart';
import 'package:wisefox/features/profile/presentation/utils/avatar_url.dart';
import 'package:wisefox/features/profile/presentation/widgets/confirm_sign_out.dart';
import 'package:wisefox/features/profile/presentation/widgets/profile_tile.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const title = 'Profile';

  @override
  Widget build(BuildContext context) {
    // Feedback dialogs come from the shell's ProfileFeedbackListener and
    // sign-out navigation from the session gate, so this only builds.
    return BlocBuilder<ProfileBloc, ProfileState>(
      buildWhen:
          (previous, current) =>
              previous.status != current.status ||
              previous.profile != current.profile ||
              previous.loadError != current.loadError,
      builder: (context, state) {
        final entity = state.profile;
        if (entity == null) {
          return AuroraPage(
            titleBar: const AuroraTitleBar(title: title),
            slivers: [
              AuroraFill(
                child:
                    state.status == ProfileStatus.failure
                        ? ErrorRetry(
                          message:
                              state.loadError ?? 'Could not load your profile.',
                          onRetry:
                              () => context.read<ProfileBloc>().add(
                                const ProfileRefreshed(),
                              ),
                        )
                        : const Center(child: CupertinoActivityIndicator()),
              ),
            ],
          );
        }
        return AuroraPage(
          titleBar: const _TitleBar(),
          header: _Header(profile: entity),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                24.w,
                12.h,
                24.w,
                MediaQuery.paddingOf(context).bottom + 32.h,
              ),
              sliver: SliverList.list(
                children: [
                  ProfileTile(
                    key: const ValueKey('profile-edit'),
                    title: 'Edit profile',
                    icon: CupertinoIcons.pencil,
                    chevron: true,
                    onTap: () => _push(context, const EditProfileScreen()),
                  ),
                  ProfileTile(
                    title: 'Settings',
                    icon: CupertinoIcons.settings,
                    chevron: true,
                    onTap: () => _push(context, const SettingsScreen()),
                  ),
                  ProfileTile(
                    title: 'Change password',
                    icon: CupertinoIcons.lock,
                    chevron: true,
                    onTap: () => _push(context, const ChangePasswordScreen()),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, CupertinoPageRoute(builder: (_) => screen));
}

class _TitleBar extends StatelessWidget {
  const _TitleBar();

  @override
  Widget build(BuildContext context) {
    return AuroraTitleBar(
      title: ProfileScreen.title,
      actions: [
        SkyIconButton(
          key: const ValueKey('profile-sign-out'),
          // An arrow leaving the box: "sign out".
          icon: CupertinoIcons.square_arrow_left,
          semanticLabel: 'Sign out',
          onPressed: () => confirmSignOut(context),
        ),
      ],
    );
  }
}

/// The avatar, name and email on the sky.
class _Header extends StatelessWidget {
  final ProfileEntity profile;

  const _Header({required this.profile});

  @override
  Widget build(BuildContext context) {
    final email = profile.email ?? '';
    return Column(
      children: [
        SizedBox(height: 18.h),
        UserAvatar(
          firstName: profile.firstName,
          avatarUrl: avatarUrlOf(profile),
          size: 112.r,
        ),
        SizedBox(height: 16.h),
        Text(
          profile.fullName.isEmpty ? 'Your profile' : profile.fullName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.white,
            fontSize: 24.sp,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        if (email.isNotEmpty) ...[
          SizedBox(height: 2.h),
          Text(
            email,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.haze, fontSize: 14.sp),
          ),
        ],
        SizedBox(height: 14.h),
      ],
    );
  }
}
