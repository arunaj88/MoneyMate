import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/core/utils/date_range.dart';
import 'package:money_mate/providers/budget_provider.dart';
import 'package:money_mate/shared/widgets/app_card.dart';
import 'package:money_mate/shared/widgets/dialogs.dart';

/// "Your monthly budget starts on the 15th of every month."
String monthlyStartDaySentence(int day, {bool shared = false}) =>
    '${shared ? 'The shared' : 'Your'} monthly budget starts on the '
    '${PeriodUtils.ordinal(day)} of every month.';

/// The monthly budget's start day on the budget screen, with a button to
/// change it.
class MonthlyStartDayCard extends StatelessWidget {
  const MonthlyStartDayCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final budget = context.watch<BudgetProvider>();
    final day = budget.monthlyStartDay;
    final shared = budget.selectedScope.isHousehold;
    final current = budget.monthly?.range;

    return AppCard(
      key: const Key('monthlyStartDayCard'),
      onTap: () => showMonthlyStartDaySheet(context),
      child: Row(
        children: [
          Icon(Icons.event_repeat_rounded, color: theme.colorScheme.primary),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly budget starting date',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  monthlyStartDaySentence(day, shared: shared),
                  key: const Key('monthlyStartDayText'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (current != null)
                  Text(
                    'Current period: ${PeriodUtils.cycleLabel(current)}',
                    key: const Key('monthlyCurrentPeriod'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            key: const Key('changeMonthlyStartDay'),
            onPressed: () => showMonthlyStartDaySheet(context),
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }
}

/// Lets the user pick the day (1–31) the selected scope's monthly budget
/// starts on.
Future<void> showMonthlyStartDaySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _MonthlyStartDaySheet(),
  );
}

class _MonthlyStartDaySheet extends StatefulWidget {
  const _MonthlyStartDaySheet();

  @override
  State<_MonthlyStartDaySheet> createState() => _MonthlyStartDaySheetState();
}

class _MonthlyStartDaySheetState extends State<_MonthlyStartDaySheet> {
  late final int _initial = context.read<BudgetProvider>().monthlyStartDay;
  late int _day = _initial;
  bool _saving = false;

  Future<void> _save() async {
    final budget = context.read<BudgetProvider>();
    final shared = budget.selectedScope.isHousehold;
    final navigator = Navigator.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Change monthly start date?',
      message:
          'Monthly budget periods will run from the '
          '${PeriodUtils.ordinal(_day)} instead of the '
          '${PeriodUtils.ordinal(_initial)}, and past months are regrouped '
          'the same way in budget history.\n\n'
          'Transactions, their dates and amounts, and your targets are not '
          'changed. The weekly budget is not affected.'
          '${shared ? '\n\nEvery household member will use the new date.' : ''}',
      confirmLabel: 'Change',
    );
    if (!confirmed || !mounted) return;
    setState(() => _saving = true);
    try {
      await budget.setMonthlyStartDay(_day);
      if (!mounted) return;
      showAppSnackBar(context, monthlyStartDaySentence(_day, shared: shared));
      navigator.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Could not save the start date', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shared = context.read<BudgetProvider>().selectedScope.isHousehold;
    final preview = PeriodUtils.monthlyCycleRange(
      DateTime.now(),
      startDay: _day,
    );
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          Spacing.lg,
          Spacing.lg,
          Spacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${shared ? 'Shared monthly' : 'Monthly'} budget starting date',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              'Pick the day of the month your monthly budget starts on.',
              style: muted,
            ),
            const SizedBox(height: Spacing.lg),
            Wrap(
              spacing: Spacing.xs,
              runSpacing: Spacing.xs,
              children: [
                for (var d = 1; d <= 31; d++)
                  SizedBox(
                    width: 44,
                    child: ChoiceChip(
                      key: Key('startDay-$d'),
                      label: SizedBox(
                        width: double.infinity,
                        child: Text('$d', textAlign: TextAlign.center),
                      ),
                      labelPadding: EdgeInsets.zero,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      showCheckmark: false,
                      selected: _day == d,
                      onSelected: _saving
                          ? null
                          : (_) => setState(() => _day = d),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.lg),
            Text(
              monthlyStartDaySentence(_day, shared: shared),
              key: const Key('startDayPreviewSentence'),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'Period now: ${PeriodUtils.cycleLabel(preview)}',
              key: const Key('startDayPreviewPeriod'),
              style: muted,
            ),
            if (_day > 28) ...[
              const SizedBox(height: Spacing.xs),
              Text(
                'In months without a ${PeriodUtils.ordinal(_day)}, the '
                'budget starts on the last day of the month.',
                style: muted,
              ),
            ],
            const SizedBox(height: Spacing.lg),
            FilledButton(
              key: const Key('saveMonthlyStartDay'),
              onPressed: _saving || _day == _initial ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
