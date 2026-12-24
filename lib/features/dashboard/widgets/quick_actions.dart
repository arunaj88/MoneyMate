import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/features/household/widgets/household_widgets.dart';
import 'package:money_mate/features/lending/lending_actions.dart';
import 'package:money_mate/features/savings/savings_actions.dart';
import 'package:money_mate/features/settings/screens/recurring_screen.dart';
import 'package:money_mate/models/savings_model.dart';
import 'package:money_mate/providers/household_provider.dart';
import 'package:money_mate/providers/loan_provider.dart';
import 'package:money_mate/providers/recurring_provider.dart';
import 'package:money_mate/providers/savings_provider.dart';

/// Dashboard shortcuts to the areas without a tab of their own. Areas that
/// are not available on this device or account are left out.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.ownership});

  /// Whose savings and loans the shortcuts open.
  final SavingsOwnership ownership;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final finance = context.finance;
    final shared = ownership == SavingsOwnership.household;
    final actions = [
      if (context.select<SavingsProvider, bool>((s) => s.isAvailable))
        _Action(
          key: const Key('quickSavings'),
          icon: Icons.savings_rounded,
          label: 'Goals',
          color: finance.warning,
          onTap: () => openSavingsScreen(context, ownership: ownership),
        ),
      if (context.select<LoanProvider, bool>((l) => l.isAvailable))
        _Action(
          key: const Key('quickLending'),
          icon: Icons.handshake_rounded,
          label: 'Lending',
          color: finance.income,
          onTap: () => openLendingScreen(
            context,
            filter: shared ? LoanFilter.household : LoanFilter.all,
          ),
        ),
      if (context.select<RecurringProvider, bool>((r) => r.isAvailable))
        _Action(
          key: const Key('quickRecurring'),
          icon: Icons.event_repeat_rounded,
          label: 'Repeats',
          color: scheme.tertiary,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const RecurringScreen()),
          ),
        ),
      if (context.select<HouseholdProvider, bool>((h) => h.isAvailable))
        _Action(
          key: const Key('quickHousehold'),
          icon: Icons.group_rounded,
          label: 'Sharing',
          color: finance.expense,
          onTap: () => openHouseholdScreen(context),
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: Spacing.sm),
          Expanded(child: actions[i]),
        ],
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.xs,
            vertical: Spacing.md,
          ),
          child: Column(
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: theme.textTheme.labelMedium),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
