import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/common/widgets/user_avatar.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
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
          if (state.status == ProfileStatus.failure) {
            return _LoadError(message: state.loadError);
          }
          return const CupertinoPageScaffold(
            child: BackgroundGradient(
              child: Center(child: CupertinoActivityIndicator()),
            ),
          );
        }
        return CupertinoPageScaffold(
          child: BackgroundGradient(
            child: Stack(
              children: [
                Positioned(
                  top: MediaQuery.of(context).padding.top + 8.h,
                  left: 0,
                  right: 0,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10.w),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        BackChevronButton(
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Text(
                          'Profile',
                          style: TextStyle(
                            color: AppColors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 22.sp,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        CupertinoButton(
                          key: const ValueKey('profile-sign-out'),
                          padding: EdgeInsets.zero,
                          onPressed: () => confirmSignOut(context),
                          // An arrow leaving the box: "sign out".
                          child: Icon(
                            CupertinoIcons.square_arrow_left,
                            size: 28.sp,
                            color: AppColors.white,
                            semanticLabel: 'Sign out',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(top: 100.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      UserAvatar(
                        firstName: entity.firstName,
                        avatarUrl: avatarUrlOf(entity),
                        size: 140.r,
                      ),
                      SizedBox(height: 10.h),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 30.w),
                        child: Text(
                          entity.fullName.isEmpty
                              ? 'Your Profile'
                              : entity.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.lightGreyish,
                            fontSize: 20.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if ((entity.email ?? '').isNotEmpty) ...[
                        SizedBox(height: 4.h),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 30.w),
                          child: Text(
                            entity.email!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.lightGreyish.withValues(
                                alpha: 0.85,
                              ),
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                      SizedBox(height: 10.h),
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: CupertinoButton(
                          padding: EdgeInsets.symmetric(
                            horizontal: 20.w,
                            vertical: 5.h,
                          ),
                          // White, not the default system blue, which
                          // reads poorly on the gradient.
                          child: Text(
                            'Edit Profile',
                            key: const ValueKey('profile-edit'),
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed:
                              () => Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder:
                                      (context) => const EditProfileScreen(),
                                ),
                              ),
                        ),
                      ),
                      SizedBox(height: 45.h),
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.all(30.r),
                          width: double.infinity,
                          height: double.infinity,
                          decoration: BoxDecoration(
                            color: AppColors.eggWhite,
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(30.0.r),
                              topRight: Radius.circular(30.0.r),
                            ),
                          ),
                          // The tab scaffold shrinks this page while a
                          // screen pushed above it has the keyboard open, so
                          // the tiles scroll instead of overflowing.
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ProfileTile(
                                  title: 'Settings',
                                  leadingIcon: CupertinoIcons.settings,
                                  trailingIcon: CupertinoIcons.arrow_right,
                                  onTap:
                                      () => Navigator.push(
                                        context,
                                        CupertinoPageRoute(
                                          builder:
                                              (context) =>
                                                  const SettingsScreen(),
                                        ),
                                      ),
                                ),
                                SizedBox(height: 10.h),
                                ProfileTile(
                                  title: 'Change Password',
                                  leadingIcon: CupertinoIcons.lock,
                                  trailingIcon: CupertinoIcons.arrow_right,
                                  onTap:
                                      () => Navigator.push(
                                        context,
                                        CupertinoPageRoute(
                                          builder:
                                              (context) =>
                                                  const ChangePasswordScreen(),
                                        ),
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LoadError extends StatelessWidget {
  final String? message;

  const _LoadError({this.message});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      child: BackgroundGradient(
        child: SafeArea(
          child: Stack(
            children: [
              BackChevronButton(padding: EdgeInsets.all(10.w)),
              ErrorRetry(
                message: message ?? 'Could not load your profile.',
                color: AppColors.lightGreyish,
                onRetry:
                    () => context.read<ProfileBloc>().add(
                      const ProfileRefreshed(),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
