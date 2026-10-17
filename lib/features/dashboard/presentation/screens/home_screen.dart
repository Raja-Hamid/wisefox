import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/bottom_nav_bar.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/expense_chart.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/gradient_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/income_card_preview.dart';
import 'package:wisefox/features/profile/presentation/screens/profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Map<String, String>> incomes = [
    {
      'title': 'Salary',
      'icon': 'assets/icons/Salary-Icon.svg',
      'amount': '10,000',
      'time': '2 days ago',
    },
    {
      'title': 'Business',
      'icon': 'assets/icons/Business-Icon.svg',
      'amount': '8,000',
      'time': '2 days ago',
    },
    {
      'title': 'Freelance',
      'icon': 'assets/icons/Freelance-Icon.svg',
      'amount': '2,000',
      'time': '4 days ago',
    },
  ];

  @override
  Widget build(BuildContext context) {
    // The shell sends DashboardStarted; this screen only refreshes. Change
    // feedback (dialogs) comes from DashboardFeedbackListener in the shell.
    return BlocBuilder<DashboardBloc, DashboardState>(
      buildWhen:
          (previous, current) =>
              previous.hasData != current.hasData ||
              previous.status != current.status ||
              previous.loadError != current.loadError,
      builder: (context, state) {
        if (!state.hasData) {
          return CupertinoPageScaffold(
            backgroundColor: AppColors.eggWhite,
            child: Center(
              child:
                  state.status == DashboardStatus.failure
                      ? _LoadError(message: state.loadError)
                      : const CupertinoActivityIndicator(),
            ),
          );
        }
        return CupertinoPageScaffold(
          backgroundColor: AppColors.eggWhite,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              CupertinoSliverRefreshControl(onRefresh: () => _refresh(context)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 20.w,
                    vertical: (kToolbarHeight * 0.75).h,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (state.status == DashboardStatus.failure)
                        Padding(
                          padding: EdgeInsets.only(bottom: 10.h),
                          child: _LoadError(message: state.loadError),
                        ),
                      BlocSelector<DashboardBloc, DashboardState, String>(
                        selector: (state) => state.user?.fullName ?? '',
                        builder:
                            (context, name) => Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                GestureDetector(
                                  child: Container(
                                    color: CupertinoColors.transparent,
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: EdgeInsets.all(12.r),
                                          decoration: BoxDecoration(
                                            color: AppColors.purple,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Text(
                                            name.isNotEmpty
                                                ? name[0].toUpperCase()
                                                : '?',
                                            style: TextStyle(
                                              color: AppColors.white,
                                              fontSize: 20.sp,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 10.w),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name.isNotEmpty
                                                  ? name
                                                  : 'Welcome',
                                              style: TextStyle(
                                                color: AppColors.black,
                                                fontSize: 15.sp,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              'Welcome Back!',
                                              style: TextStyle(
                                                color: AppColors.grey,
                                                fontSize: 12.sp,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  onTap:
                                      () => Navigator.push(
                                        context,
                                        CupertinoPageRoute(
                                          builder: (context) => ProfileScreen(),
                                        ),
                                      ),
                                ),
                                Spacer(),
                                Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.lightGreyish.withValues(
                                      alpha: 0.5,
                                    ),
                                    border: Border.all(
                                      color: AppColors.offWhite,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.all(8.r),
                                    child: SvgPicture.asset(
                                      'assets/icons/Sun.svg',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                      ),
                      SizedBox(height: 10.h),
                      BlocSelector<
                        DashboardBloc,
                        DashboardState,
                        ({double balance, double income, double spending})
                      >(
                        selector:
                            (state) => (
                              balance: state.totalBalance,
                              income: state.totalIncome,
                              spending: state.totalSpending,
                            ),
                        builder:
                            (context, totals) => GradientCard(
                              height: 240.h,
                              padding: EdgeInsets.all(20.r),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Total Balance',
                                    style: TextStyle(
                                      color: AppColors.offWhite,
                                      fontSize: 20.sp,
                                    ),
                                  ),
                                  Text(
                                    'Rs.${totals.balance}',
                                    style: TextStyle(
                                      color: AppColors.offWhite,
                                      fontSize: 45.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: 20.h),
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      vertical: 15.h,
                                      horizontal: 30.w,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.white.withValues(
                                        alpha: 0.4,
                                      ),
                                      border: Border.all(
                                        color: AppColors.white.withValues(
                                          alpha: 0.1,
                                        ),
                                      ),
                                      borderRadius: BorderRadius.circular(22.r),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Income',
                                              style: TextStyle(
                                                color: AppColors.white,
                                                fontSize: 12.sp,
                                              ),
                                            ),
                                            Text(
                                              '+${totals.income}',
                                              style: TextStyle(
                                                color: AppColors.lightGreen,
                                                fontSize: 20.sp,
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(
                                          width: 35.w,
                                          height: 35.h,
                                          child: VerticalDivider(
                                            color: AppColors.white,
                                            thickness: 1,
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Spendings',
                                              style: TextStyle(
                                                color: AppColors.white,
                                                fontSize: 12.sp,
                                              ),
                                            ),
                                            Text(
                                              '-${totals.spending}',
                                              style: TextStyle(
                                                color: AppColors.white,
                                                fontSize: 20.sp,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                      ),
                      SizedBox(height: 10.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Your incomes',
                            style: TextStyle(
                              color: AppColors.black,
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            child: Text(
                              'See all',
                              style: TextStyle(
                                color: AppColors.purple,
                                fontSize: 12.sp,
                              ),
                            ),
                            onPressed:
                                () => switchTab(context, AppTab.transactions),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: 160.h,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: incomes.length,
                          padding: EdgeInsets.symmetric(vertical: 10.h),
                          itemBuilder: (context, index) {
                            return Padding(
                              padding: EdgeInsets.only(right: 20.w),
                              child: IncomeCardPreview(
                                title: incomes[index]['title']!,
                                icon: incomes[index]['icon']!,
                                amount: incomes[index]['amount']!,
                                time: incomes[index]['time']!,
                                height: 140.h,
                                width: 140.w,
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Your expense chart',
                            style: TextStyle(
                              color: AppColors.black,
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            child: Text(
                              'See all',
                              style: TextStyle(
                                color: AppColors.purple,
                                fontSize: 12.sp,
                              ),
                            ),
                            onPressed:
                                () => switchTab(context, AppTab.statistics),
                          ),
                        ],
                      ),
                      SizedBox(height: 10.h),
                      ExpenseChart(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<DashboardBloc>();
    bloc.add(const DashboardRefreshed());
    await bloc.stream.firstWhere((state) => !state.isLoading);
  }
}

/// Inline fetch error with a Retry button (no modal for fetches).
class _LoadError extends StatelessWidget {
  final String? message;

  const _LoadError({this.message});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message ?? "Couldn't load your data.",
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.grey, fontSize: 14.sp),
        ),
        CupertinoButton(
          child: Text(
            'Retry',
            style: TextStyle(color: AppColors.purple, fontSize: 14.sp),
          ),
          onPressed:
              () =>
                  context.read<DashboardBloc>().add(const DashboardRefreshed()),
        ),
      ],
    );
  }
}
