import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/core/utils/money.dart';
import 'package:money_mate/models/budget_model.dart';
import 'package:money_mate/models/report_models.dart';
import 'package:money_mate/models/savings_model.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/providers/budget_provider.dart';
import 'package:money_mate/providers/savings_provider.dart';
import 'package:money_mate/providers/settings_provider.dart';
import 'package:money_mate/features/savings/savings_actions.dart';
import 'package:money_mate/shared/widgets/app_card.dart';
import 'package:money_mate/shared/widgets/label_amount_row.dart';

/// What was left of the income of every finished budget month of [scope],
/// added up.
/// Kept apart from savings goals until the user moves it into one.
class BudgetSavingsCard extends StatefulWidget {
  const BudgetSavingsCard({super.key, required this.scope});

  final DataScope scope;

  @override
  State<BudgetSavingsCard> createState() => _BudgetSavingsCardState();
}

class _BudgetSavingsCardState extends State<BudgetSavingsCard> {
  /// Months listed before "Show all".
  static const int _recentCount = 3;

  BudgetSavings? _savings;

  /// Leftover money not in a goal yet.
  int _leftToMove = 0;
  bool _failed = false;
  bool _showAll = false;
  int _loadToken = 0;
  Object? _loadedKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadIfChanged();
  }

  @override
  void didUpdateWidget(BudgetSavingsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope != widget.scope) _savings = null;
    _loadIfChanged();
  }

  /// Loads again whenever budgets, targets, expenses or goals changed.
  void _loadIfChanged() {
    final revision = Provider.of<BudgetProvider>(context).revision;
    final goalsVersion = Provider.of<SavingsProvider>(context).version;
    final key = (widget.scope, revision, goalsVersion);
    if (key == _loadedKey) return;
    _loadedKey = key;
    _load();
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    final budgets = context.read<BudgetProvider>();
    final goals = context.read<SavingsProvider>();
    final scope = widget.scope;
    BudgetSavings? loaded;
    var left = 0;
    try {
      final result = await budgets.loadSavings(scope);
      left = await goals.leftToMove(scope, result);
      loaded = result;
    } catch (e) {
      debugPrint('BudgetSavingsCard failed to load: $e');
    }
    if (!mounted || token != _loadToken) return;
    setState(() {
      _failed = loaded == null;
      _savings = loaded ?? _savings;
      if (loaded != null) _leftToMove = left;
    });
  }

  SavingsOwnership get _ownership => widget.scope.isPersonal
      ? SavingsOwnership.personal
      : SavingsOwnership.household;

  /// The move button, or how to get a goal to move the money to.
  List<Widget> _moveSection(
    BudgetSavings savings,
    CurrencyFormatter formatter,
    TextStyle? muted,
  ) {
    final moved = savings.totalMinor - _leftToMove;
    final hasGoal = context
        .watch<SavingsProvider>()
        .goalsOf(_ownership)
        .any((g) => g.isActive);
    return [
      if (moved > 0) ...[
        const SizedBox(height: Spacing.xs),
        Text(
          _leftToMove > 0
              ? '${formatter.format(moved)} moved to goals · '
                    '${formatter.format(_leftToMove)} left to move'
              : 'All of it has been moved to goals.',
          key: const Key('budgetSavingsMoved'),
          style: muted,
        ),
      ],
      if (_leftToMove > 0) ...[
        const SizedBox(height: Spacing.sm),
        if (hasGoal)
          FilledButton.tonalIcon(
            key: const Key('moveBudgetSavings'),
            // Without the older transactions the leftover may be overstated.
            onPressed: savings.isComplete
                ? () => showMoneySheet(
                    context,
                    type: SavingsEntryType.deposit,
                    ownership: _ownership,
                    budgetLeftoverMinor: _leftToMove,
                  )
                : null,
            icon: const Icon(Icons.savings_outlined),
            label: const Text('Move to savings'),
          )
        else ...[
          Text(
            'Create an active savings goal to move this money into.',
            style: muted,
          ),
          TextButton.icon(
            key: const Key('createGoalForBudgetSavings'),
            onPressed: () => openGoalForm(context, ownership: _ownership),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create a goal'),
          ),
        ],
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatter = context.select<SettingsProvider, CurrencyFormatter>(
      (s) => s.formatter,
    );
    final savings = _savings;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final List<Widget> content;
    if (savings == null) {
      content = [
        if (_failed)
          Row(
            children: [
              Expanded(
                child: Text('Could not load budget savings.', style: muted),
              ),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ],
          )
        else
          Text('Calculating…', style: muted),
      ];
    } else if (savings.months.isEmpty) {
      content = [
        Text(
          'Set a monthly budget. When the budget month ends, whatever is '
          'left of its income appears here.',
          key: const Key('budgetSavingsEmpty'),
          style: muted,
        ),
      ];
    } else {
      final months = _showAll
          ? savings.months
          : savings.months.take(_recentCount).toList();
      content = [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatter.format(savings.totalMinor),
            key: const Key('budgetSavingsTotal'),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: context.finance.income,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        ..._moveSection(savings, formatter, muted),
        const SizedBox(height: Spacing.sm),
        for (final m in months) _MonthRow(month: m, formatter: formatter),
        if (savings.months.length > _recentCount)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('budgetSavingsShowAll'),
              onPressed: () => setState(() => _showAll = !_showAll),
              child: Text(
                _showAll
                    ? 'Show fewer'
                    : 'Show all ${savings.months.length} months',
              ),
            ),
          ),
        if (!savings.isComplete) ...[
          const SizedBox(height: Spacing.xs),
          Text(
            'Older transactions could not be loaded, so earlier months may '
            'be wrong. Connect to the internet and refresh.',
            key: const Key('budgetSavingsIncomplete'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
      ];
    }

    return AppCard(
      key: Key(
        'budgetSavings-${widget.scope.isPersonal ? 'personal' : 'household'}',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Left over from budget months',
            subtitle: 'Income minus expenses of each finished budget month',
          ),
          const SizedBox(height: Spacing.sm),
          ...content,
        ],
      ),
    );
  }
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.month, required this.formatter});

  final PeriodTotals month;
  final CurrencyFormatter formatter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = month.netMinor;
    final overspent = remaining < 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
      child: LabelAmountRow(
        label: Text(
          PeriodUtils.cycleLabel(month.range),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium,
        ),
        amount: Text(
          overspent
              ? '${formatter.format(-remaining)} overspent'
              : formatter.format(BudgetSavings.savedIn(month)),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: overspent ? context.finance.expense : null,
          ),
        ),
      ),
    );
  }
}
