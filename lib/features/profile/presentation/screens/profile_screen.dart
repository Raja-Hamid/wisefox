import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/profile/domain/entities/profile_entity.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/change_password_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/edit_profile_screen.dart';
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
          return CupertinoPageScaffold(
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
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: () => Navigator.of(context).pop(),
                          child: Icon(
                            CupertinoIcons.back,
                            size: 28.sp,
                            color: AppColors.white,
                          ),
                        ),
                        Text(
                          'Profile',
                          style: TextStyle(
                            color: AppColors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 22.sp,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed:
                              () => context.read<ProfileBloc>().add(
                                const SignOutRequested(),
                              ),
                          child: Icon(
                            CupertinoIcons.square_arrow_right,
                            size: 28.sp,
                            color: AppColors.white,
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
                      Container(
                        padding: EdgeInsets.all(75.r),
                        decoration: BoxDecoration(
                          color: AppColors.purple,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          _initial(entity),
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 55.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Text(
                        entity.fullName,
                        style: TextStyle(
                          color: AppColors.lightGreyish,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 15.h),
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: CupertinoButton(
                          padding: EdgeInsets.symmetric(
                            horizontal: 20.w,
                            vertical: 5.h,
                          ),
                          child: Text('Edit Profile'),
                          onPressed:
                              () => Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (context) => EditProfileScreen(),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ProfileTile(
                                title: 'Settings',
                                leadingIcon: CupertinoIcons.settings,
                                trailingIcon: CupertinoIcons.arrow_right,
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
                                            (context) => ChangePasswordScreen(),
                                      ),
                                    ),
                              ),
                            ],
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

  static String _initial(ProfileEntity entity) {
    final name = entity.firstName?.trim() ?? '';
    return name.isEmpty ? '?' : name[0].toUpperCase();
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
              CupertinoButton(
                padding: EdgeInsets.all(10.w),
                onPressed: () => Navigator.of(context).maybePop(),
                child: Icon(
                  CupertinoIcons.back,
                  size: 28.sp,
                  color: AppColors.white,
                ),
              ),
              Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 30.w),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        message ?? 'Could not load your profile.',
                        style: TextStyle(
                          color: AppColors.lightGreyish,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 15.h),
                      CupertinoButton(
                        child: const Text('Retry'),
                        onPressed:
                            () => context.read<ProfileBloc>().add(
                              const ProfileRefreshed(),
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
