import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/empty_state.dart';
import 'package:wisefox/core/common/widgets/error_retry.dart';
import 'package:wisefox/core/utilities/app_assets.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/dialog_helpers.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:wisefox/features/dashboard/presentation/utils/transaction_period.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/gradient_segmented_control.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/income_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/spendings_card.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_form_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transactions_segment.dart';

enum _CardAction { edit, delete }

/// The user's currency code, defaulting to PKR.
String _currencyOf(DashboardState state) {
  final code = state.user?.currency?.trim() ?? '';
  return code.isEmpty ? 'PKR' : code;
}

/// The Transactions tab: incomes or spendings (newest first) for a period,
/// with a count and total, pull-to-refresh, add (+), edit (tap) and
/// Edit/Delete (long-press).
///
/// The segment comes from the shell's [TransactionsSegmentScope] when there
/// is one, so other tabs can preselect it; otherwise from [initialKind].
/// Changes go to [DashboardBloc]; their dialogs come from the shell's
/// DashboardFeedbackListener.
class MainTransactionsScreen extends StatefulWidget {
  /// Source of "now" for the period filter and the form's default date.
  final DateTime Function()? clock;

  /// Segment shown first when no [TransactionsSegmentScope] is above.
  final TransactionKind initialKind;

  const MainTransactionsScreen({
    super.key,
    this.clock,
    this.initialKind = TransactionKind.income,
  });

  @override
  State<MainTransactionsScreen> createState() => _MainTransactionsScreenState();
}

class _MainTransactionsScreenState extends State<MainTransactionsScreen> {
  ValueNotifier<TransactionKind>? _scope;
  late TransactionKind _localKind = widget.initialKind;
  TransactionPeriod _period = TransactionPeriod.thisMonth;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  TransactionKind get _kind => _scope?.value ?? _localKind;

  bool get _isIncome => _kind == TransactionKind.income;

  set _kind(TransactionKind kind) {
    final scope = _scope;
    if (scope != null) {
      scope.value = kind; // _onScopeChanged rebuilds.
    } else {
      setState(() => _localKind = kind);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = TransactionsSegmentScope.maybeOf(context);
    if (scope != _scope) {
      _scope?.removeListener(_onScopeChanged);
      _scope = scope?..addListener(_onScopeChanged);
    }
  }

  @override
  void dispose() {
    _scope?.removeListener(_onScopeChanged);
    super.dispose();
  }

  void _onScopeChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppColors.eggWhite,
      navigationBar: CupertinoNavigationBar(
        automaticallyImplyLeading: false,
        middle: Text(
          'Main Transactions',
          style: TextStyle(
            color: AppColors.lightBlack,
            fontSize: 25.sp,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: SafeArea(
        child: BlocBuilder<DashboardBloc, DashboardState>(
          buildWhen:
              (previous, current) =>
                  previous.hasData != current.hasData ||
                  previous.status != current.status ||
                  previous.loadError != current.loadError ||
                  previous.incomes != current.incomes ||
                  previous.spendings != current.spendings ||
                  previous.user?.currency != current.user?.currency,
          builder: (context, state) {
            if (!state.hasData) {
              return state.status == DashboardStatus.failure
                  ? ErrorRetry(
                    message: state.loadError ?? "Couldn't load your data.",
                    onRetry: () => _retry(context),
                  )
                  : const Center(child: CupertinoActivityIndicator());
            }
            return Stack(
              children: [
                _content(context, state),
                Positioned(right: 20.w, bottom: 20.h, child: _addButton()),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, DashboardState state) {
    final currency = _currencyOf(state);
    final now = _now();
    final incomes =
        _isIncome
            ? (state.incomes
                .where((e) => _period.contains(e.date, now))
                .toList()
              ..sort((a, b) => b.date.compareTo(a.date)))
            : const <IncomeEntity>[];
    final spendings =
        _isIncome
            ? const <SpendingEntity>[]
            : (state.spendings
                .where((e) => _period.contains(e.date, now))
                .toList()
              ..sort((a, b) => b.date.compareTo(a.date)));
    final count = _isIncome ? incomes.length : spendings.length;
    final total =
        _isIncome
            ? incomes.fold<double>(0, (sum, e) => sum + e.amount)
            : spendings.fold<double>(0, (sum, e) => sum + e.amount);

    return CustomScrollView(
      key: const ValueKey('transactions-scroll'),
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverRefreshControl(onRefresh: () => _refresh(context)),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.status == DashboardStatus.failure)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10.h),
                    child: ErrorRetry(
                      message: state.loadError ?? "Couldn't refresh your data.",
                      onRetry: () => _retry(context),
                    ),
                  ),
                GradientSegmentedControl(
                  selectedSegment: _kind.segment,
                  onValueChanged: (value) {
                    if (value != null) {
                      _kind = TransactionKindLabel.fromSegment(value);
                    }
                  },
                ),
                SizedBox(height: 16.h),
                _PeriodChips(
                  selected: _period,
                  onSelected: (period) => setState(() => _period = period),
                ),
                SizedBox(height: 16.h),
                _SummaryHeader(
                  count: count,
                  noun:
                      _isIncome
                          ? (count == 1 ? 'income' : 'incomes')
                          : (count == 1 ? 'spending' : 'spendings'),
                  period: _period,
                  total:
                      _isIncome || total == 0
                          ? formatMoney(total, currency: currency)
                          : formatMoney(-total, currency: currency),
                ),
                SizedBox(height: 16.h),
              ],
            ),
          ),
        ),
        if (count == 0)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: 80.h),
              child: EmptyState(
                key: const ValueKey('transactions-empty'),
                asset:
                    _isIncome ? AppAssets.dollarCircle : AppAssets.emptyWallet,
                title: _emptyTitle(),
                message: 'Tap + to add one.',
                actionLabel: _isIncome ? 'Add income' : 'Add spending',
                onAction: () => _add(context, currency),
              ),
            ),
          )
        else
          SliverPadding(
            // Bottom room so the + button never covers the last row.
            padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 100.h),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16.w,
                mainAxisSpacing: 16.h,
                mainAxisExtent: 170.h,
              ),
              delegate: SliverChildBuilderDelegate(childCount: count, (
                context,
                index,
              ) {
                if (_isIncome) {
                  final income = incomes[index];
                  return IncomeCard(
                    key: ValueKey('transaction-income-${income.id ?? index}'),
                    income: income,
                    currency: currency,
                    onTap: () => _editIncome(context, income, currency),
                    onLongPress:
                        () => _incomeOptions(context, income, currency),
                  );
                }
                final spending = spendings[index];
                return SpendingsCard(
                  key: ValueKey('transaction-spending-${spending.id ?? index}'),
                  spending: spending,
                  currency: currency,
                  onTap: () => _editSpending(context, spending, currency),
                  onLongPress:
                      () => _spendingOptions(context, spending, currency),
                );
              }),
            ),
          ),
      ],
    );
  }

  String _emptyTitle() {
    final noun = _isIncome ? 'incomes' : 'spendings';
    switch (_period) {
      case TransactionPeriod.thisMonth:
        return 'No $noun this month';
      case TransactionPeriod.lastMonth:
        return 'No $noun last month';
      case TransactionPeriod.last3Months:
        return 'No $noun in the last 3 months';
      case TransactionPeriod.thisYear:
        return 'No $noun this year';
      case TransactionPeriod.all:
        return 'No $noun yet';
    }
  }

  Widget _addButton() {
    final spendings = !_isIncome;
    return Builder(
      builder:
          (context) => Semantics(
            button: true,
            label: spendings ? 'Add spending' : 'Add income',
            excludeSemantics: true,
            child: Container(
              height: 60.r,
              width: 60.r,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30.r),
                border: Border.all(
                  color:
                      spendings
                          ? const Color(0xffB87CD2).withValues(alpha: 0.45)
                          : const Color(0xff367C2D).withValues(alpha: 0.15),
                ),
              ),
              child: CupertinoButton(
                key: const ValueKey('transactions-add'),
                padding: EdgeInsets.zero,
                sizeStyle: CupertinoButtonSize.large,
                color:
                    spendings
                        ? const Color(0xffB87CD2).withValues(alpha: 0.40)
                        : const Color(0xffA5EA75),
                borderRadius: BorderRadius.circular(30.r),
                onPressed:
                    () => _add(
                      context,
                      _currencyOf(context.read<DashboardBloc>().state),
                    ),
                child: Icon(
                  CupertinoIcons.add,
                  color:
                      spendings
                          ? const Color(0xffB87CD2)
                          : const Color(0xff4EA016),
                  size: 30.sp,
                ),
              ),
            ),
          ),
    );
  }

  // ---- Actions ------------------------------------------------------------

  Future<void> _add(BuildContext context, String currency) async {
    final bloc = context.read<DashboardBloc>();
    if (_isIncome) {
      final result = await TransactionFormSheet.showIncome(
        context,
        currency: currency,
        clock: widget.clock,
      );
      if (result != null) bloc.add(AddIncomeRequested(entity: result));
    } else {
      final result = await TransactionFormSheet.showSpending(
        context,
        currency: currency,
        clock: widget.clock,
      );
      if (result != null) bloc.add(AddSpendingRequested(entity: result));
    }
  }

  Future<void> _editIncome(
    BuildContext context,
    IncomeEntity income,
    String currency,
  ) async {
    final bloc = context.read<DashboardBloc>();
    final result = await TransactionFormSheet.showIncome(
      context,
      initial: income,
      currency: currency,
      clock: widget.clock,
    );
    if (result == null || result == income || result.id == null) return;
    bloc.add(UpdateIncomeRequested(entity: result));
  }

  Future<void> _editSpending(
    BuildContext context,
    SpendingEntity spending,
    String currency,
  ) async {
    final bloc = context.read<DashboardBloc>();
    final result = await TransactionFormSheet.showSpending(
      context,
      initial: spending,
      currency: currency,
      clock: widget.clock,
    );
    if (result == null || result == spending || result.id == null) return;
    bloc.add(UpdateSpendingRequested(entity: result));
  }

  Future<_CardAction?> _options(BuildContext context, String title) =>
      DialogHelpers.showActionSheet<_CardAction>(
        context,
        title: title,
        actions: const [
          ('Edit', false, _CardAction.edit),
          ('Delete', true, _CardAction.delete),
        ],
      );

  Future<void> _incomeOptions(
    BuildContext context,
    IncomeEntity income,
    String currency,
  ) async {
    final bloc = context.read<DashboardBloc>();
    final amount = formatMoney(income.amount, currency: currency);
    final action = await _options(context, '${income.type.label} · $amount');
    if (!context.mounted) return;
    switch (action) {
      case _CardAction.edit:
        await _editIncome(context, income, currency);
      case _CardAction.delete:
        final id = income.id;
        if (id == null) return;
        final ok = await DialogHelpers.showConfirm(
          context,
          title: 'Delete this income?',
          message:
              '${income.type.label}, $amount on ${shortDate(income.date)} '
              'will be removed.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (ok) bloc.add(DeleteIncomeRequested(id: id));
      case null:
        return;
    }
  }

  Future<void> _spendingOptions(
    BuildContext context,
    SpendingEntity spending,
    String currency,
  ) async {
    final bloc = context.read<DashboardBloc>();
    final amount = formatMoney(spending.amount, currency: currency);
    final action = await _options(
      context,
      '${spending.category.label} · $amount',
    );
    if (!context.mounted) return;
    switch (action) {
      case _CardAction.edit:
        await _editSpending(context, spending, currency);
      case _CardAction.delete:
        final id = spending.id;
        if (id == null) return;
        final ok = await DialogHelpers.showConfirm(
          context,
          title: 'Delete this spending?',
          message:
              '${spending.category.label}, $amount on '
              '${shortDate(spending.date)} will be removed.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (ok) bloc.add(DeleteSpendingRequested(id: id));
      case null:
        return;
    }
  }

  static void _retry(BuildContext context) =>
      context.read<DashboardBloc>().add(const DashboardRefreshed());

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<DashboardBloc>();
    final done = bloc.stream.firstWhere((state) => !state.isLoading);
    bloc.add(const DashboardRefreshed());
    try {
      await done.timeout(const Duration(seconds: 30));
    } on TimeoutException {
      // Stop the spinner; the bloc still reports the result when it lands.
    } on StateError {
      // The bloc closed before the refresh finished.
    }
  }
}

/// One-choice chips for the period filter.
class _PeriodChips extends StatelessWidget {
  final TransactionPeriod selected;
  final ValueChanged<TransactionPeriod> onSelected;

  const _PeriodChips({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36.h,
      // Five chips: built eagerly, so every one is reachable.
      child: SingleChildScrollView(
        key: const ValueKey('transactions-periods'),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            for (final period in TransactionPeriod.values) ...[
              if (period.index > 0) SizedBox(width: 8.w),
              _chip(period),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(TransactionPeriod period) {
    final isSelected = period == selected;
    return Semantics(
      button: true,
      selected: isSelected,
      label: period.label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('period-${period.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(period),
        child: Container(
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: 14.w),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.darkBlue : AppColors.white,
            border: Border.all(
              color:
                  isSelected
                      ? AppColors.darkBlue
                      : AppColors.darkGrey.withValues(alpha: 0.3),
            ),
            borderRadius: BorderRadius.circular(18.r),
          ),
          child: Text(
            period.label,
            style: TextStyle(
              color: isSelected ? AppColors.white : AppColors.lightBlack,
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// "3 incomes · This month" and the period's total.
class _SummaryHeader extends StatelessWidget {
  final int count;
  final String noun;
  final TransactionPeriod period;
  final String total;

  const _SummaryHeader({
    required this.count,
    required this.noun,
    required this.period,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '$count $noun · ${period.label}',
            key: const ValueKey('transactions-count'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.grey, fontSize: 13.sp),
          ),
        ),
        SizedBox(width: 10.w),
        Flexible(
          // Align fills the Flexible's share of the row, so the total sits
          // at the right edge; FittedBox only shrinks a very long amount.
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                total,
                key: const ValueKey('transactions-total'),
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.lightBlack,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
