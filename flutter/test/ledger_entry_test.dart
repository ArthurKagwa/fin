import 'package:fintrack/features/expenses/application/expense.dart';
import 'package:fintrack/features/income/application/income_event.dart';
import 'package:fintrack/features/ledger/application/ledger_entry.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense({
  required String id,
  required int amountMinor,
  required DateTime on,
  String bucketId = 'b1',
  String? payee,
  DateTime? deletedAt,
}) =>
    Expense(
      id: id,
      bucketId: bucketId,
      amountMinor: amountMinor,
      occurredOn: on,
      payee: payee,
      deletedAt: deletedAt,
    );

IncomeEvent _income({
  required String id,
  required int amountMinor,
  required DateTime on,
  String source = 'Acme',
  IncomeKind kind = IncomeKind.paycheque,
  DateTime? deletedAt,
}) =>
    IncomeEvent(
      id: id,
      kind: kind,
      amountMinor: amountMinor,
      occurredOn: on,
      source: source,
      deletedAt: deletedAt,
    );

String _name(String id) => id == 'b1' ? 'Groceries' : 'Bucket';

void main() {
  group('buildLedger', () {
    test('merges both sides newest first', () {
      final entries = buildLedger(
        expenses: [_expense(id: 'e1', amountMinor: 500, on: DateTime(2026, 7, 10))],
        incomes: [_income(id: 'i1', amountMinor: 9000, on: DateTime(2026, 7, 20))],
        bucketNameFor: _name,
      );

      expect(entries.map((e) => e.id), ['i1', 'e1']);
      expect(entries.first.direction, LedgerDirection.moneyIn);
      expect(entries.last.direction, LedgerDirection.moneyOut);
    });

    test('amounts stay positive; direction carries the sign', () {
      final entries = buildLedger(
        expenses: [_expense(id: 'e1', amountMinor: 500, on: DateTime(2026, 7, 10))],
        incomes: const [],
        bucketNameFor: _name,
      );

      expect(entries.single.amountMinor, 500, reason: 'never stored negative');
      expect(entries.single.signedMinor, -500);
    });

    test('drops soft-deleted records from both collections', () {
      final entries = buildLedger(
        expenses: [
          _expense(
            id: 'e1',
            amountMinor: 500,
            on: DateTime(2026, 7, 10),
            deletedAt: DateTime(2026, 7, 11),
          ),
        ],
        incomes: [
          _income(
            id: 'i1',
            amountMinor: 900,
            on: DateTime(2026, 7, 12),
            deletedAt: DateTime(2026, 7, 13),
          ),
        ],
        bucketNameFor: _name,
      );

      expect(entries, isEmpty, reason: 'soft deletes exist only so undo works');
    });

    test('falls back to the bucket name when an expense has no payee', () {
      final entries = buildLedger(
        expenses: [_expense(id: 'e1', amountMinor: 500, on: DateTime(2026, 7, 10))],
        incomes: const [],
        bucketNameFor: _name,
      );

      expect(entries.single.title, 'Groceries');
    });

    test('treats a blank payee as absent', () {
      final entries = buildLedger(
        expenses: [
          _expense(id: 'e1', amountMinor: 500, on: DateTime(2026, 7, 10), payee: '   '),
        ],
        incomes: const [],
        bucketNameFor: _name,
      );

      expect(entries.single.title, 'Groceries');
    });

    test('orders same-day entries stably rather than flickering', () {
      final day = DateTime(2026, 7, 10);
      final first = buildLedger(
        expenses: [
          _expense(id: 'e2', amountMinor: 1, on: day),
          _expense(id: 'e1', amountMinor: 2, on: day),
        ],
        incomes: const [],
        bucketNameFor: _name,
      );
      final second = buildLedger(
        expenses: [
          _expense(id: 'e1', amountMinor: 2, on: day),
          _expense(id: 'e2', amountMinor: 1, on: day),
        ],
        incomes: const [],
        bucketNameFor: _name,
      );

      expect(first.map((e) => e.id), second.map((e) => e.id));
    });
  });

  group('LedgerTotals', () {
    test('sums each direction and nets them', () {
      final totals = LedgerTotals.of(
        buildLedger(
          expenses: [
            _expense(id: 'e1', amountMinor: 500, on: DateTime(2026, 7, 10)),
            _expense(id: 'e2', amountMinor: 250, on: DateTime(2026, 7, 11)),
          ],
          incomes: [_income(id: 'i1', amountMinor: 9000, on: DateTime(2026, 7, 20))],
          bucketNameFor: _name,
        ),
      );

      expect(totals.inMinor, 9000);
      expect(totals.outMinor, 750);
      expect(totals.netMinor, 8250);
    });

    test('reports a negative net when the month overspends', () {
      final totals = LedgerTotals.of(
        buildLedger(
          expenses: [_expense(id: 'e1', amountMinor: 9000, on: DateTime(2026, 7, 10))],
          incomes: [_income(id: 'i1', amountMinor: 500, on: DateTime(2026, 7, 1))],
          bucketNameFor: _name,
        ),
      );

      expect(totals.netMinor, -8500);
    });

    test('an empty month is zero, not an error', () {
      const totals = LedgerTotals(inMinor: 0, outMinor: 0);
      expect(totals.netMinor, 0);
    });
  });
}
