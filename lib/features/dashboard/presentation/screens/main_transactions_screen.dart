import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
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
import 'package:wisefox/features/dashboard/presentation/screens/home_screen.dart'
    show MinuteTicker;
import 'package:wisefox/features/dashboard/presentation/utils/category_icons.dart';
import 'package:wisefox/features/dashboard/presentation/utils/transaction_period.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_form_sheet.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transaction_row.dart';
import 'package:wisefox/features/dashboard/presentation/widgets/transactions_segment.dart';

enum _RowAction { edit, delete }

/// The user's currency code, defaulting to PKR.
String _currencyOf(DashboardState state) {
  final code = state.user?.currency?.trim() ?? '';
  return code.isEmpty ? 'PKR' : code;
}

/// The Transactions tab: incomes or spendings for a period, newest first and
/// grouped by day, with a count and total, pull-to-refresh, add (+), edit
/// (tap) and Edit/Delete (long-press).
///
/// A [MinuteTicker] keeps the period and the day headers ("Today") right when
/// the screen stays open past midnight.
///
/// The segment comes from the shell's [TransactionsSegmentScope] when there
/// is one, so other tabs can preselect it; otherwise from [initialKind].
/// Changes go to [DashboardBloc]; their dialogs come from the shell's
/// DashboardFeedbackListener.
class MainTransactionsScreen extends StatefulWidget {
  /// Source of "now" for the period filter, the day headers and the form's
  /// default date.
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
    return MinuteTicker(
      builder:
          (context) => BlocBuilder<DashboardBloc, DashboardState>(
            buildWhen:
                (previous, current) =>
                    previous.hasData != current.hasData ||
                    previous.status != current.status ||
                    previous.loadError != current.loadError ||
                    previous.incomes != current.incomes ||
                    previous.spendings != current.spendings ||
                    previous.user?.currency != current.user?.currency,
            builder:
                (context, state) =>
                    state.hasData
                        ? _content(context, state)
                        : _withoutData(context, state),
          ),
    );
  }

  /// The first load, or its failure.
  Widget _withoutData(BuildContext context, DashboardState state) {
    return AuroraPage(
      titleBar: const AuroraTabTitle('Transactions'),
      // About as tall as the loaded sky, so the snow hardly moves.
      header: SizedBox(height: 134.h),
      slivers: [
        AuroraFill(
          child:
              state.status == DashboardStatus.failure
                  ? ErrorRetry(
                    message: state.loadError ?? "Couldn't load your data.",
                    onRetry: () => _retry(context),
                  )
                  : const Center(child: CupertinoActivityIndicator()),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, DashboardState state) {
    final currency = _currencyOf(state);
    final now = _now();
    final List<DayGroup<Object>> days =
        _isIncome
            ? _days<IncomeEntity>(state.incomes, (e) => e.date, (e) => e.amount)
            : _days<SpendingEntity>(
              state.spendings,
              (e) => e.date,
              (e) => e.amount,
            );
    // One flat list of headers and rows, so the sliver builds only what is on
    // screen.
    final items = <Object>[
      for (final day in days) ...[day, ...day.entries],
    ];
    final count = items.length - days.length;
    final total = days.fold<double>(0, (sum, day) => sum + day.total);

    return AuroraPage(
      scrollKey: const ValueKey('transactions-scroll'),
      onRefresh: () => _refresh(context),
      floating: AddFab(
        key: const ValueKey('transactions-add'),
        semanticLabel: _isIncome ? 'Add income' : 'Add spending',
        onPressed: () => _add(context, currency),
      ),
      titleBarHeight:
          kMinInteractiveDimensionCupertino +
          10 +
          SkySegmentedControl.heightOf(context),
      titleBar: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuroraTabTitle(
            'Transactions',
            trailing: _PeriodButton(
              period: _period,
              onPressed: () => _choosePeriod(context),
            ),
          ),
          const SizedBox(height: 10),
          SkySegmentedControl<TransactionKind>(
            segments: {
              for (final kind in TransactionKind.values) kind: kind.label,
            },
            selected: _kind,
            onChanged: (kind) => _kind = kind,
          ),
        ],
      ),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 18.h),
          _Summary(
            total: formatMoney(total, currency: currency),
            count:
                _isIncome
                    ? '$count ${count == 1 ? 'income' : 'incomes'}'
                    : '$count ${count == 1 ? 'spending' : 'spendings'}',
          ),
        ],
      ),
      slivers: [
        if (state.status == DashboardStatus.failure)
          SliverToBoxAdapter(
            child: ErrorRetry(
              message: state.loadError ?? "Couldn't refresh your data.",
              onRetry: () => _retry(context),
            ),
          ),
        if (count == 0)
          AuroraFill(
            child: Padding(
              padding: EdgeInsets.only(bottom: _addButtonRoom),
              child: EmptyState(
                key: const ValueKey('transactions-empty'),
                asset:
                    _isIncome ? AppAssets.dollarCircle : AppAssets.emptyWallet,
                title: _emptyTitle(),
                message: 'Tap + to add one.',
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, _bottomRoom(context)),
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder:
                  (context, index) => switch (items[index]) {
                    final DayGroup<Object> day => TransactionDayHeader(
                      heading: dayHeading(day.day, now),
                      total: day.total,
                      currency: currency,
                      isFirst: index == 0,
                    ),
                    final IncomeEntity income => TransactionRow(
                      key: ValueKey('transaction-income-${income.id ?? index}'),
                      category: income.type.label,
                      icon: income.type.categoryIcon,
                      tint: income.type.tint,
                      amount: income.amount,
                      isIncome: true,
                      currency: currency,
                      date: income.date,
                      description: income.description,
                      onTap: () => _editIncome(context, income, currency),
                      onLongPress:
                          () => _incomeOptions(context, income, currency),
                    ),
                    final SpendingEntity spending => TransactionRow(
                      key: ValueKey(
                        'transaction-spending-${spending.id ?? index}',
                      ),
                      category: spending.category.label,
                      icon: spending.category.categoryIcon,
                      tint: spending.category.tint,
                      amount: spending.amount,
                      isIncome: false,
                      currency: currency,
                      date: spending.date,
                      description: spending.description,
                      onTap: () => _editSpending(context, spending, currency),
                      onLongPress:
                          () => _spendingOptions(context, spending, currency),
                    ),
                    _ => const SizedBox.shrink(),
                  },
            ),
          ),
      ],
    );
  }

  /// The [entries] of the chosen period, newest first, by day.
  List<DayGroup<T>> _days<T>(
    List<T> entries,
    DateTime Function(T) dateOf,
    double Function(T) amountOf,
  ) {
    final now = _now();
    final shown =
        entries.where((e) => _period.contains(dateOf(e), now)).toList()
          ..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
    return groupByDay(shown, dateOf: dateOf, amountOf: amountOf);
  }

  /// Room for the + button: its inset, its size and a gap.
  double get _addButtonRoom => 18.h + 60.r + 16.h;

  /// Bottom room so the last row scrolls clear of the + button above the tab
  /// bar.
  double _bottomRoom(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + _addButtonRoom;

  Future<void> _choosePeriod(BuildContext context) async {
    final picked = await showCupertinoModalPopup<TransactionPeriod>(
      context: context,
      builder: (context) => _PeriodSheet(selected: _period),
    );
    if (picked != null && mounted) setState(() => _period = picked);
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

  Future<_RowAction?> _options(BuildContext context, String title) =>
      DialogHelpers.showActionSheet<_RowAction>(
        context,
        title: title,
        actions: const [
          ('Edit', false, _RowAction.edit),
          ('Delete', true, _RowAction.delete),
        ],
      );

  Future<void> _incomeOptions(
    BuildContext context,
    IncomeEntity income,
    String currency,
  ) async {
    final bloc = context.read<DashboardBloc>();
    final amount = formatMoney(income.amount, currency: currency);
    final action = await _options(context, '${income.type.label}, $amount');
    if (!context.mounted) return;
    switch (action) {
      case _RowAction.edit:
        await _editIncome(context, income, currency);
      case _RowAction.delete:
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
      '${spending.category.label}, $amount',
    );
    if (!context.mounted) return;
    switch (action) {
      case _RowAction.edit:
        await _editSpending(context, spending, currency);
      case _RowAction.delete:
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

/// The period's total and count.
class _Summary extends StatelessWidget {
  final String total;
  final String count;

  const _Summary({required this.total, required this.count});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            total,
            key: const ValueKey('transactions-total'),
            maxLines: 1,
            style: TextStyle(
              color: AppColors.white,
              fontSize: 28.sp,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
        ),
        Text(
          count,
          key: const ValueKey('transactions-count'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.haze, fontSize: 13.sp),
        ),
      ],
    );
  }
}

/// Shows the period; tapping it changes it.
class _PeriodButton extends StatelessWidget {
  final TransactionPeriod period;
  final VoidCallback onPressed;

  const _PeriodButton({required this.period, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Period, ${period.label}',
      // The child's semantics are excluded, so the tap is declared here.
      onTap: onPressed,
      excludeSemantics: true,
      child: SkyPillButton(
        key: const ValueKey('transactions-period'),
        label: period.label,
        icon: CupertinoIcons.calendar,
        onPressed: onPressed,
      ),
    );
  }
}

/// Every period, with a tick on the [selected] one. Closes with the choice.
class _PeriodSheet extends StatelessWidget {
  final TransactionPeriod selected;

  const _PeriodSheet({required this.selected});

  @override
  Widget build(BuildContext context) {
    return CupertinoActionSheet(
      title: Text(
        'Show transactions from',
        style: DialogHelpers.messageStyle(context),
      ),
      actions: [
        for (final period in TransactionPeriod.values)
          Semantics(
            selected: period == selected,
            child: CupertinoActionSheetAction(
              key: ValueKey('period-${period.name}'),
              onPressed: () => Navigator.of(context).pop(period),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Balances the tick, so the labels stay centred.
                  SizedBox(width: 28.r),
                  Flexible(
                    child: Text(
                      period.label,
                      textAlign: TextAlign.center,
                      style: DialogHelpers.actionStyle(
                        context,
                        bold: period == selected,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 28.r,
                    child:
                        period == selected
                            ? Icon(
                              CupertinoIcons.checkmark_alt,
                              size: 20.r,
                              color: AppColors.indigo,
                            )
                            : null,
                  ),
                ],
              ),
            ),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          'Cancel',
          style: DialogHelpers.actionStyle(context, bold: true),
        ),
      ),
    );
  }
}
