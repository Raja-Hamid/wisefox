import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_bottom_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/gradient_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/savings_card.dart';

class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key});

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  @override
  Widget build(BuildContext context) {
    // Dialogs for adds come from DashboardFeedbackListener in the shell.
    return BlocBuilder<DashboardBloc, DashboardState>(
      buildWhen:
          (previous, current) =>
              previous.savings != current.savings ||
              previous.user?.currency != current.user?.currency ||
              previous.hasData != current.hasData ||
              previous.status != current.status ||
              previous.loadError != current.loadError,
      builder: (context, state) {
        final savings = state.savings;
        final currency = state.user?.currency ?? 'PKR';
        return CupertinoPageScaffold(
          backgroundColor: AppColors.eggWhite,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: Column(
              children: [
                SizedBox(height: (kToolbarHeight * 0.75).h),
                GradientCard(
                  height: 300.h,
                  padding: EdgeInsets.all(20.r),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Savings',
                        style: TextStyle(
                          color: AppColors.offWhite,
                          fontSize: 28.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 30.h),
                      Container(
                        height: 60.h,
                        width: 60.w,
                        decoration: BoxDecoration(
                          color: AppColors.lightGreen.withValues(alpha: 0.19),
                          border: Border.all(
                            color: AppColors.lightGreen.withValues(alpha: 0.25),
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(8.r),
                          child: SvgPicture.asset(
                            AppAssets.savings,
                            colorFilter: ColorFilter.mode(
                              AppColors.lightGreen,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 30.h),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatMoney(state.totalSaved, currency: currency),
                          maxLines: 1,
                          style: TextStyle(
                            color: AppColors.lightGreyish,
                            fontSize: 38.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 20.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'My Active Savings',
                      style: TextStyle(
                        color: AppColors.black,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      child: Text(
                        '+ Add New',
                        style: TextStyle(
                          color: AppColors.purple,
                          fontSize: 12.sp,
                        ),
                      ),
                      onPressed: () async {
                        final bloc = context.read<DashboardBloc>();
                        final result =
                            await showCupertinoModalPopup<SavingEntity>(
                              context: context,
                              builder:
                                  (context) => CupertinoPopupSurface(
                                    isSurfacePainted: true,
                                    child: SavingsBottomSheet(),
                                  ),
                            );
                        if (result != null) {
                          bloc.add(AddSavingRequested(entity: result));
                        }
                      },
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                Expanded(
                  child:
                      !state.hasData
                          ? Center(
                            child:
                                state.status == DashboardStatus.failure
                                    ? _LoadError(message: state.loadError)
                                    : const CupertinoActivityIndicator(),
                          )
                          : ListView.builder(
                            itemCount: savings.length,
                            scrollDirection: Axis.vertical,
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            physics: BouncingScrollPhysics(),
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: EdgeInsets.only(bottom: 20.h),
                                child: SavingsCard(
                                  description: savings[index].description,
                                  category: savings[index].category,
                                  savedAmount: savings[index].savedAmount,
                                  totalAmount: savings[index].totalAmount,
                                  deadline: savings[index].deadline,
                                  currency: currency,
                                  height: 175.h,
                                ),
                              );
                            },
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

/// Inline fetch error with a Retry button (no modal for fetches).
class _LoadError extends StatelessWidget {
  final String? message;

  const _LoadError({this.message});

  @override
  Widget build(BuildContext context) {
    return ErrorRetry(
      message: message ?? "Couldn't load your savings.",
      onRetry:
          () => context.read<DashboardBloc>().add(const DashboardRefreshed()),
    );
  }
}
