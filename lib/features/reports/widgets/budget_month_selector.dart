import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/providers/report_provider.dart';

/// Steps through budget months with arrows, or picks one from a list, while
/// the "Budget month" report is shown.
class BudgetMonthSelector extends StatelessWidget {
  const BudgetMonthSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = context.watch<ReportProvider>();
    final back = report.budgetMonthsBack;
    return Row(
      children: [
        IconButton(
          key: const Key('previousBudgetMonth'),
          tooltip: 'Previous budget month',
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: back < ReportProvider.budgetMonthsShown - 1
              ? () => report.selectBudgetMonth(back + 1)
              : null,
        ),
        Expanded(
          child: OutlinedButton(
            key: const Key('pickBudgetMonth'),
            onPressed: () => showBudgetMonthPicker(context),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    PeriodUtils.cycleLabel(report.range),
                    key: const Key('selectedBudgetMonth'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const Icon(Icons.arrow_drop_down_rounded),
              ],
            ),
          ),
        ),
        IconButton(
          key: const Key('nextBudgetMonth'),
          tooltip: 'Next budget month',
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: back > 0 ? () => report.selectBudgetMonth(back - 1) : null,
        ),
      ],
    );
  }
}

/// Lists the budget months, newest first, and opens the chosen one's report.
Future<void> showBudgetMonthPicker(BuildContext context) async {
  final report = context.read<ReportProvider>();
  final months = report.budgetMonths;
  final picked = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              0,
              Spacing.lg,
              Spacing.sm,
            ),
            child: Text(
              'Choose a budget month',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: months.length,
              itemBuilder: (context, i) => ListTile(
                key: Key('budgetMonth-$i'),
                title: Text(PeriodUtils.cycleLabel(months[i])),
                subtitle: i == 0 ? const Text('Current budget month') : null,
                selected: i == report.budgetMonthsBack,
                trailing: i == report.budgetMonthsBack
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop(i),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  if (picked != null) await report.selectBudgetMonth(picked);
}
