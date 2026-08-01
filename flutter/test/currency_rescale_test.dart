import 'package:fintrack/core/utils/currency_rescale.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('rescaleMinor', () {
    test('leaves same-precision currencies untouched', () {
      // USD → GBP: both two-decimal, so the integer already means the same
      // money and touching it would be corruption.
      expect(rescaleMinor(1234, fromDecimals: 2, toDecimals: 2), 1234);
    });

    test('narrows precision, preserving the value the user sees', () {
      // $12.34 → ¥12, not ¥1234.
      expect(rescaleMinor(1234, fromDecimals: 2, toDecimals: 0), 12);
    });

    test('widens precision', () {
      // ¥12 → $12.00
      expect(rescaleMinor(12, fromDecimals: 0, toDecimals: 2), 1200);
    });

    test('rounds half away from zero rather than truncating', () {
      // Truncation would bias every amount toward zero and make a column of
      // expenses quietly under-total.
      expect(rescaleMinor(1250, fromDecimals: 2, toDecimals: 0), 13);
      expect(rescaleMinor(1249, fromDecimals: 2, toDecimals: 0), 12);
    });

    test('rounds negatives symmetrically', () {
      expect(rescaleMinor(-1250, fromDecimals: 2, toDecimals: 0), -13);
      expect(rescaleMinor(-1249, fromDecimals: 2, toDecimals: 0), -12);
    });

    test('handles three-decimal currencies', () {
      // KWD (3dp) → USD (2dp)
      expect(rescaleMinor(12345, fromDecimals: 3, toDecimals: 2), 1235);
    });

    test('zero stays zero in both directions', () {
      expect(rescaleMinor(0, fromDecimals: 2, toDecimals: 0), 0);
      expect(rescaleMinor(0, fromDecimals: 0, toDecimals: 2), 0);
    });
  });

  group('rescaleMoneyFields', () {
    test('writes nothing when the precision is unchanged', () {
      final changes = rescaleMoneyFields(
        {'amountMinor': 1234},
        fromCurrency: 'USD',
        toCurrency: 'GBP',
      );
      expect(changes, isEmpty, reason: 'an empty map means no Firestore write');
    });

    test('rescales top-level money and ignores everything else', () {
      final changes = rescaleMoneyFields(
        {'amountMinor': 1234, 'payee': 'Claude', 'sortOrder': 3},
        fromCurrency: 'USD',
        toCurrency: 'JPY',
      );
      expect(changes, {'amountMinor': 12});
      expect(changes.containsKey('payee'), isFalse);
      expect(changes.containsKey('sortOrder'), isFalse,
          reason: 'a plain int that is not money must not be touched');
    });

    test('rescales money nested inside arrays', () {
      // incomeEvents.deductions[] and recurringPayments.ratePeriods[]
      final changes = rescaleMoneyFields(
        {
          'deductions': [
            {'id': '0', 'label': 'Tax', 'amountMinor': 5000, 'sortOrder': 0},
          ],
        },
        fromCurrency: 'USD',
        toCurrency: 'JPY',
      );
      expect((changes['deductions'] as List).first, {
        'id': '0',
        'label': 'Tax',
        'amountMinor': 50,
        'sortOrder': 0,
      });
    });

    test('rescales bucketPlans, whose keys are document ids', () {
      // The one money field the `*Minor` naming convention cannot reach.
      final changes = rescaleMoneyFields(
        {
          'bucketPlans': {'bucket-a': 1234, 'bucket-b': 5000},
        },
        fromCurrency: 'USD',
        toCurrency: 'JPY',
      );
      expect(changes['bucketPlans'], {'bucket-a': 12, 'bucket-b': 50});
    });

    test('covers every money field on a monthly plan at once', () {
      final changes = rescaleMoneyFields(
        {
          'expectedIncomes': [
            {'id': 'i1', 'label': 'Salary', 'amountMinor': 250000, 'sortOrder': 0},
          ],
          'bucketPlans': {'b1': 1234},
        },
        fromCurrency: 'USD',
        toCurrency: 'JPY',
      );
      expect((changes['expectedIncomes'] as List).first['amountMinor'], 2500);
      expect(changes['bucketPlans'], {'b1': 12});
    });

    test('reads doubles that round-tripped through JSON', () {
      // The repositories all read money through `num` for this reason.
      final changes = rescaleMoneyFields(
        {'amountMinor': 1234.0},
        fromCurrency: 'USD',
        toCurrency: 'JPY',
      );
      expect(changes['amountMinor'], 12);
    });

    test('an empty bucketPlans map produces no write', () {
      final changes = rescaleMoneyFields(
        {'bucketPlans': <String, dynamic>{}},
        fromCurrency: 'USD',
        toCurrency: 'JPY',
      );
      expect(changes, isEmpty);
    });
  });
}
