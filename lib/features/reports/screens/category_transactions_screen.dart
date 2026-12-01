import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/core/utils/money.dart';
import 'package:money_mate/models/category_model.dart';
import 'package:money_mate/models/transaction_model.dart';
import 'package:money_mate/providers/household_provider.dart';
import 'package:money_mate/providers/report_provider.dart';
import 'package:money_mate/providers/settings_provider.dart';
import 'package:money_mate/shared/widgets/app_card.dart';
import 'package:money_mate/shared/widgets/category_avatar.dart';
import 'package:money_mate/shared/widgets/state_views.dart';
import 'package:money_mate/shared/widgets/transaction_tile.dart';
import 'package:money_mate/features/household/widgets/household_widgets.dart';
import 'package:money_mate/features/transactions/transaction_actions.dart';

/// Opens the expenses behind one category of the current report.
Future<void> openCategoryTransactions(
  BuildContext context,
  CategoryModel category,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => CategoryTransactionsScreen(category: category),
  ),
);

/// The expenses of [category] in the report's current range and scope.
///
/// The list comes from [ReportProvider.categoryTransactions], which applies
/// the same rules as the report's category totals, so the total shown here
/// matches the report. It reloads whenever the report does (after an edit,
/// delete or sync).
class CategoryTransactionsScreen extends StatefulWidget {
  const CategoryTransactionsScreen({super.key, required this.category});

  final CategoryModel category;

  @override
  State<CategoryTransactionsScreen> createState() =>
      _CategoryTransactionsScreenState();
}

class _CategoryTransactionsScreenState
    extends State<CategoryTransactionsScreen> {
  static const Object _unset = Object();

  Object? _loadedFor = _unset;
  List<TransactionModel>? _items;
  bool _failed = false;
  int _token = 0;

  Future<void> _load(ReportProvider report) async {
    final token = ++_token;
    try {
      final items = await report.categoryTransactions(widget.category.id);
      if (!mounted || token != _token) return;
      setState(() {
        _items = items;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Loading category transactions failed: $e');
      if (!mounted || token != _token) return;
      setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    _load(context.read<ReportProvider>());
  }

  @override
  Widget build(BuildContext context) {
    final report = context.watch<ReportProvider>();
    final data = report.data;
    // A new report (edit, delete, sync, scope or range change) means a new
    // list; the previous one stays visible until it arrives.
    if (!identical(data, _loadedFor)) {
      _loadedFor = data;
      _load(report);
    }
    final formatter = context.watch<SettingsProvider>().formatter;
    final items = _items;

    final Widget body;
    if (items == null && _failed) {
      body = Center(
        child: ErrorState(
          message: 'Could not load these transactions.',
          onRetry: _retry,
        ),
      );
    } else if (items == null) {
      body = const LoadingView();
    } else {
      body = RefreshIndicator(
        onRefresh: report.refresh,
        child: _CategoryTransactionList(
          category: widget.category,
          items: items,
          range: data?.range ?? report.range,
          scope: data?.scope ?? const ScopeFilter.personal(),
          note: report.historyNote,
          isLoading: report.isLoading,
          formatter: formatter,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('${widget.category.name} transactions')),
      body: body,
    );
  }
}

class _CategoryTransactionList extends StatelessWidget {
  const _CategoryTransactionList({
    required this.category,
    required this.items,
    required this.range,
    required this.scope,
    required this.note,
    required this.isLoading,
    required this.formatter,
  });

  final CategoryModel category;
  final List<TransactionModel> items;
  final DateRange range;
  final ScopeFilter scope;
  final String? note;
  final bool isLoading;
  final CurrencyFormatter formatter;

  @override
  Widget build(BuildContext context) {
    final report = context.read<ReportProvider>();
    final household = context.watch<HouseholdProvider>();
    final theme = Theme.of(context);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.sm,
        Spacing.lg,
        Spacing.xxl,
      ),
      children: [
        _SummaryCard(
          category: category,
          items: items,
          range: range,
          scope: scope,
          isLoading: isLoading,
          formatter: formatter,
        ),
        if (note != null) ...[
          const SizedBox(height: Spacing.md),
          Row(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(child: Text(note!, style: theme.textTheme.bodySmall)),
            ],
          ),
        ],
        const SizedBox(height: Spacing.lg),
        if (items.isEmpty)
          EmptyState(
            key: const Key('categoryTransactionsEmpty'),
            icon: Icons.receipt_long_rounded,
            title: 'No ${category.name} expenses',
            message:
                'Nothing was spent in this category in the selected '
                'period.',
            compact: true,
          )
        else
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
              child: Column(
                children: [
                  for (final t in items)
                    _CategoryTransactionRow(
                      key: ValueKey(t.id),
                      transaction: t,
                      category: category,
                      cloudOnly: report.isCloudOnly(t.id),
                      sharedLabel: sharedLabelFor(household, t),
                      formatter: formatter,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.category,
    required this.items,
    required this.range,
    required this.scope,
    required this.isLoading,
    required this.formatter,
  });

  final CategoryModel category;
  final List<TransactionModel> items;
  final DateRange range;
  final ScopeFilter scope;
  final bool isLoading;
  final CurrencyFormatter formatter;

  String get _scopeLabel {
    if (!scope.includesShared) return 'Personal';
    return scope.includePersonal ? 'Personal & household' : 'Household';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final total = items.fold<int>(0, (s, t) => s + t.amountMinor);
    final count = items.length;
    final average = count == 0 ? 0 : total ~/ count;
    final f = DateFormat('d MMM yyyy');

    return AppCard(
      key: const Key('categoryTransactionsSummary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryAvatar(category: category, size: 44),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${f.format(range.start)} – ${f.format(range.lastDay)}',
                      style: muted,
                    ),
                  ],
                ),
              ),
              if (isLoading)
                const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          Chip(
            visualDensity: VisualDensity.compact,
            avatar: Icon(
              scope.includesShared && !scope.includePersonal
                  ? Icons.home_rounded
                  : Icons.person_rounded,
              size: 16,
            ),
            label: Text(_scopeLabel, key: const Key('categoryScopeLabel')),
          ),
          const SizedBox(height: Spacing.md),
          Row(
            children: [
              Expanded(
                child: _Figure(
                  label: 'Total spent',
                  value: formatter.format(total),
                  valueKey: const Key('categoryTotal'),
                  color: context.finance.expense,
                ),
              ),
              Expanded(
                child: _Figure(
                  label: 'Transactions',
                  value: '$count',
                  valueKey: const Key('categoryCount'),
                ),
              ),
              Expanded(
                child: _Figure(
                  label: 'Average',
                  value: formatter.format(average),
                  valueKey: const Key('categoryAverage'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.valueKey,
    this.color,
  });

  final String label;
  final String value;
  final Key valueKey;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            key: valueKey,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// One expense, using the shared transaction tile and actions. Cloud-only
/// records are not on this device, so they can be deleted but not edited.
class _CategoryTransactionRow extends StatelessWidget {
  const _CategoryTransactionRow({
    super.key,
    required this.transaction,
    required this.category,
    required this.cloudOnly,
    required this.sharedLabel,
    required this.formatter,
  });

  final TransactionModel transaction;
  final CategoryModel category;
  final bool cloudOnly;
  final String? sharedLabel;
  final CurrencyFormatter formatter;

  @override
  Widget build(BuildContext context) {
    final menu = PopupMenuButton<String>(
      tooltip: 'More',
      icon: const Icon(Icons.more_vert_rounded, size: 20),
      onSelected: (value) {
        if (value == 'edit') {
          openTransactionForm(context, transaction: transaction);
        } else if (value == 'delete') {
          confirmAndDeleteTransaction(context, transaction);
        }
      },
      itemBuilder: (_) => [
        if (!cloudOnly)
          const PopupMenuItem(
            value: 'edit',
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('Edit'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        const PopupMenuItem(
          value: 'delete',
          child: ListTile(
            leading: Icon(Icons.delete_outline_rounded),
            title: Text('Delete'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );

    return TransactionTile(
      transaction: transaction,
      category: category,
      formatter: formatter,
      showDate: true,
      sharedLabel: sharedLabel,
      onTap: cloudOnly
          ? null
          : () => openTransactionForm(context, transaction: transaction),
      trailing: cloudOnly
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Tooltip(
                  message: 'Stored in the cloud',
                  child: Icon(
                    Icons.cloud_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                menu,
              ],
            )
          : menu,
    );
  }
}
