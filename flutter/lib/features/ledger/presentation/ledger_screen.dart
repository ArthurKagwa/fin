import 'package:fintrack/core/utils/money.dart';
import 'package:fintrack/features/buckets/data/bucket_repository.dart';
import 'package:fintrack/features/expenses/data/expense_repository.dart';
import 'package:fintrack/features/income/data/income_repository.dart';
import 'package:fintrack/features/ledger/application/ledger_entry.dart';
import 'package:fintrack/features/ledger/presentation/ledger_row.dart';
import 'package:fintrack/features/planning/application/monthly_plan.dart';
import 'package:fintrack/features/profile/data/profile_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Both sides of the book for one month, newest first.
///
/// Replaces the income-only "Money In" tab: money going out was only ever
/// visible per-bucket or on the dashboard's last-five list, so there was no
/// one place to read the month as a running account.
class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({super.key});

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  late DateTime _month = normaliseMonth(DateTime.now());

  bool get _canGoForward => _month.isBefore(normaliseMonth(DateTime.now()));

  void _step(int months) {
    setState(() {
      _month = normaliseMonth(DateTime(_month.year, _month.month + months));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = ref.watch(currencyCodeProvider);
    final expenses = ref.watch(expensesForMonthProvider(_month));
    final incomes = ref.watch(incomeEventsForMonthProvider(_month));
    final buckets = ref.watch(allBucketsProvider);

    final names = {
      for (final bucket in buckets.asData?.value ?? []) bucket.id: bucket.name,
    };
    final entries = buildLedger(
      expenses: expenses.asData?.value ?? const [],
      incomes: incomes.asData?.value ?? const [],
      bucketNameFor: (id) => names[id] ?? 'Bucket',
    );
    final totals = LedgerTotals.of(entries);
    final loading = expenses.isLoading || incomes.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: Text('Transactions', style: theme.textTheme.headlineMedium),
      ),
      body: Column(
        children: [
          _MonthBar(
            month: _month,
            canGoForward: _canGoForward,
            onPrevious: () => _step(-1),
            onNext: _canGoForward ? () => _step(1) : null,
          ),
          _TotalsBar(totals: totals, currency: currency),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : entries.isEmpty
                    ? _EmptyState(month: _month)
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                        itemCount: entries.length,
                        itemBuilder: (context, index) => LedgerRow(
                          entry: entries[index],
                          currency: currency,
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.canGoForward,
    required this.onPrevious,
    this.onNext,
  });

  final DateTime month;
  final bool canGoForward;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Previous month',
          ),
          Expanded(
            child: Text(
              formatMonth(month),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            // Disabled rather than hidden, so the control doesn't jump around
            // as you page back from the current month.
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Next month',
          ),
        ],
      ),
    );
  }
}

class _TotalsBar extends StatelessWidget {
  const _TotalsBar({required this.totals, required this.currency});

  final LedgerTotals totals;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final net = totals.netMinor;

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Total(
            label: 'In',
            value: formatMoney(totals.inMinor, currency: currency),
            color: colorScheme.primary,
          ),
          _Total(
            label: 'Out',
            value: formatMoney(totals.outMinor, currency: currency),
            color: colorScheme.error,
          ),
          _Total(
            label: 'Net',
            // The sign is carried by the label rather than a minus buried in
            // the digits, which is easy to miss at a glance.
            value: '${net < 0 ? '−' : ''}'
                '${formatMoney(net.abs(), currency: currency)}',
            color: net < 0 ? colorScheme.error : colorScheme.primary,
          ),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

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
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.swap_vert,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'Nothing in ${formatMonth(month)}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Money in and money out will both show up here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
