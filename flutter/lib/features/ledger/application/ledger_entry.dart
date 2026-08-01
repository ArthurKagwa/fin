import 'package:fintrack/features/expenses/application/expense.dart';
import 'package:fintrack/features/income/application/income_event.dart';

enum LedgerDirection { moneyIn, moneyOut }

/// One line in the ledger, from either side of the book.
///
/// Income and expenses are stored in separate collections with different
/// shapes; this is the flattened view they share so a single list can show
/// both. Amounts stay positive — [direction] carries the sign, and
/// [signedMinor] applies it — so formatting code never has to guess whether a
/// negative number means an expense or a refund.
class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.direction,
    required this.amountMinor,
    required this.occurredOn,
    required this.title,
    this.subtitle,
  });

  final String id;
  final LedgerDirection direction;

  /// Always positive.
  final int amountMinor;
  final DateTime occurredOn;
  final String title;
  final String? subtitle;

  bool get isMoneyIn => direction == LedgerDirection.moneyIn;

  int get signedMinor => isMoneyIn ? amountMinor : -amountMinor;
}

/// Merges both sides of the book into one newest-first list.
///
/// Soft-deleted records are dropped: they are still in Firestore so that undo
/// works, but they are not part of the ledger.
List<LedgerEntry> buildLedger({
  required List<Expense> expenses,
  required List<IncomeEvent> incomes,
  required String Function(String bucketId) bucketNameFor,
}) {
  final entries = <LedgerEntry>[
    for (final income in incomes)
      if (!income.isDeleted)
        LedgerEntry(
          id: income.id,
          direction: LedgerDirection.moneyIn,
          amountMinor: income.amountMinor,
          occurredOn: income.occurredOn,
          title: income.source,
          subtitle: income.isPaycheque ? 'Paycheque' : 'Income',
        ),
    for (final expense in expenses)
      if (!expense.isDeleted)
        LedgerEntry(
          id: expense.id,
          direction: LedgerDirection.moneyOut,
          amountMinor: expense.amountMinor,
          occurredOn: expense.occurredOn,
          title: expense.payee?.trim().isNotEmpty ?? false
              ? expense.payee!.trim()
              : bucketNameFor(expense.bucketId),
          subtitle: bucketNameFor(expense.bucketId),
        ),
  ];

  // Newest first, with id as a tiebreak so two entries on the same day hold a
  // stable order across rebuilds instead of flickering past each other.
  entries.sort((a, b) {
    final byDate = b.occurredOn.compareTo(a.occurredOn);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  });
  return entries;
}

/// In, out and net for a set of ledger entries.
class LedgerTotals {
  const LedgerTotals({required this.inMinor, required this.outMinor});

  factory LedgerTotals.of(List<LedgerEntry> entries) {
    var moneyIn = 0;
    var moneyOut = 0;
    for (final entry in entries) {
      if (entry.isMoneyIn) {
        moneyIn += entry.amountMinor;
      } else {
        moneyOut += entry.amountMinor;
      }
    }
    return LedgerTotals(inMinor: moneyIn, outMinor: moneyOut);
  }

  final int inMinor;
  final int outMinor;

  int get netMinor => inMinor - outMinor;
}
