import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/core/utils/money.dart';
import 'package:money_mate/models/scope_models.dart';
import 'package:money_mate/providers/budget_provider.dart';
import 'package:money_mate/shared/widgets/app_card.dart';
import 'package:money_mate/shared/widgets/label_amount_row.dart';

/// Income, expenses and what is left of one budget month of [scope], with
/// arrows to earlier months. The figures match the "Budget month" report.
class BudgetMonthCard extends StatefulWidget {
  const BudgetMonthCard({
    super.key,
    required this.scope,
    required this.formatter,
    required this.onOpenBudget,
    this.onOpenSavings,
  });

  final DataScope scope;
  final CurrencyFormatter formatter;
  final VoidCallback onOpenBudget;

  /// Opens the savings screen, where leftover money is moved to a goal; null
  /// when savings are unavailable.
  final VoidCallback? onOpenSavings;

  @override
  State<BudgetMonthCard> createState() => _BudgetMonthCardState();
}

class _BudgetMonthCardState extends State<BudgetMonthCard> {
  /// 0 is the running budget month, 1 the one before it, and so on.
  int _back = 0;

  @override
  void didUpdateWidget(BudgetMonthCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope != widget.scope) _back = 0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final finance = context.finance;
    final formatter = widget.formatter;
    final set = context.watch<BudgetProvider>().setFor(widget.scope);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final header = SectionHeader(
      title: 'Household budget month',
      actionLabel: 'Budget',
      onAction: widget.onOpenBudget,
    );
    if (set == null || set.monthlyTotals.isEmpty) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            Text('Loading…', style: muted),
          ],
        ),
      );
    }

    final month = set.monthlyTotals[_back];
    final budget = set.monthlyHistory[_back];
    final left = month.netMinor;
    final running = _back == 0;
    final budgetLeft = budget.remainingMinor;

    Widget row(String label, String value, {Color? color, Key? key}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
      child: LabelAmountRow(
        label: Text(label, style: theme.textTheme.bodyMedium),
        amount: Text(
          value,
          key: key,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ),
    );

    return AppCard(
      key: const Key('householdBudgetMonthCard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          Row(
            children: [
              IconButton(
                key: const Key('dashboardPreviousBudgetMonth'),
                tooltip: 'Previous budget month',
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: _back < set.monthlyTotals.length - 1
                    ? () => setState(() => _back++)
                    : null,
              ),
              Expanded(
                child: Text(
                  PeriodUtils.cycleLabel(month.range),
                  key: const Key('dashboardBudgetMonth'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                key: const Key('dashboardNextBudgetMonth'),
                tooltip: 'Next budget month',
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: running ? null : () => setState(() => _back--),
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          Text(
            left < 0
                ? 'Spent more than income'
                : running
                ? 'Left so far'
                : 'Left over',
            style: muted,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatter.format(left.abs()),
              key: const Key('budgetMonthLeft'),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: left < 0 ? finance.expense : finance.income,
              ),
            ),
          ),
          const SizedBox(height: Spacing.sm),
          row(
            'Income',
            formatter.format(month.incomeMinor),
            color: finance.income,
          ),
          row(
            'Expenses',
            formatter.format(month.expenseMinor),
            color: finance.expense,
          ),
          if (budgetLeft != null)
            row(
              'Monthly budget of ${formatter.format(budget.targetMinor!)}',
              budgetLeft < 0
                  ? '${formatter.format(-budgetLeft)} over'
                  : '${formatter.format(budgetLeft)} left',
              key: const Key('budgetMonthTarget'),
              color: budgetLeft < 0 ? finance.expense : null,
            ),
          // Months without a target are not offered as savings.
          if (left > 0 && budgetLeft != null && widget.onOpenSavings != null)
            if (running)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.xs),
                child: Text(
                  'What is left when this budget month ends can be moved to '
                  'savings.',
                  style: muted,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: Spacing.sm),
                child: FilledButton.tonalIcon(
                  key: const Key('budgetMonthOpenSavings'),
                  onPressed: widget.onOpenSavings,
                  icon: const Icon(Icons.savings_outlined),
                  label: const Text('Open savings'),
                ),
              ),
        ],
      ),
    );
  }
}
