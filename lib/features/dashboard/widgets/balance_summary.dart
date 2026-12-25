import 'package:flutter/material.dart';

import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/core/utils/money.dart';

/// The available balance and this month's income and expenses, drawn on the
/// dashboard's ink header.
class BalanceSummary extends StatelessWidget {
  const BalanceSummary({
    super.key,
    required this.balanceMinor,
    required this.monthIncomeMinor,
    required this.monthExpenseMinor,
    required this.formatter,
    this.title = 'Total balance',
    this.savedMinor,
    this.onSavingsTap,
    this.monthLabel,
  });

  /// Label above the balance (e.g. "Household balance").
  final String title;

  final int balanceMinor;
  final int monthIncomeMinor;
  final int monthExpenseMinor;
  final CurrencyFormatter formatter;

  /// Money held in savings goals, shown under the balance when not null.
  final int? savedMinor;
  final VoidCallback? onSavingsTap;

  /// Dates the month figures cover, shown when not null (a budget month that
  /// is not a calendar month).
  final String? monthLabel;

  @override
  Widget build(BuildContext context) {
    final finance = context.finance;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: finance.onHeroMuted,
          ),
        ),
        const SizedBox(height: Spacing.xs),
        TweenAnimationBuilder<double>(
          tween: Tween(end: balanceMinor.toDouble()),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatter.format(value.round()),
              key: const Key('balanceText'),
              style: theme.textTheme.displaySmall?.copyWith(
                color: finance.onHero,
              ),
            ),
          ),
        ),
        if (savedMinor != null) ...[
          const SizedBox(height: Spacing.md),
          _SavingsChip(
            text: 'In savings: ${formatter.format(savedMinor!)}',
            onTap: onSavingsTap,
          ),
        ],
        const SizedBox(height: Spacing.xl),
        if (monthLabel != null) ...[
          Text(
            'Budget month: $monthLabel',
            key: const Key('balanceMonthLabel'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: finance.onHeroMuted,
            ),
          ),
          const SizedBox(height: Spacing.sm),
        ],
        if (monthIncomeMinor > 0) ...[
          _SpentOfIncomeBar(
            incomeMinor: monthIncomeMinor,
            expenseMinor: monthExpenseMinor,
          ),
          const SizedBox(height: Spacing.md),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Figure(
                label: 'Month income',
                value: formatter.format(monthIncomeMinor),
                color: finance.accent,
              ),
            ),
            const SizedBox(width: Spacing.lg),
            Expanded(
              child: _Figure(
                label: 'Month expenses',
                value: formatter.format(monthExpenseMinor),
                color: AppColors.gold,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SavingsChip extends StatelessWidget {
  const _SavingsChip({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final finance = context.finance;
    return Material(
      color: finance.onHero.withValues(alpha: 0.1),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('balanceSavingsChip'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.md,
            vertical: Spacing.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.savings_rounded,
                size: 16,
                color: AppColors.gold,
              ),
              const SizedBox(width: Spacing.sm),
              Flexible(
                child: Text(
                  text,
                  key: const Key('balanceSavedText'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: finance.onHero,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: finance.onHeroMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How much of the month's income is spent: gold for spent, soft green for
/// what is left.
class _SpentOfIncomeBar extends StatelessWidget {
  const _SpentOfIncomeBar({
    required this.incomeMinor,
    required this.expenseMinor,
  });

  final int incomeMinor;
  final int expenseMinor;

  @override
  Widget build(BuildContext context) {
    final spent = (expenseMinor / incomeMinor).clamp(0.0, 1.0);
    return Semantics(
      label: 'Income spent this month',
      value: '${(expenseMinor / incomeMinor * 100).round()} percent',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: spent),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 8,
            color: AppColors.gold,
            backgroundColor: context.finance.accent,
          ),
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final finance = context.finance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: finance.onHeroMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(color: finance.onHero),
          ),
        ),
      ],
    );
  }
}
