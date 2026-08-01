import 'package:fintrack/core/utils/currency.dart';

/// Converts a stored minor-unit amount between two currencies' precisions.
///
/// Amounts are persisted as integers in minor units, so the same integer means
/// different money in different currencies: 123456 is $1,234.56 in a
/// two-decimal currency but ¥123,456 in a zero-decimal one. Changing the
/// currency code without touching the data would silently multiply every
/// balance by 100.
///
/// This preserves the *major* value the user sees — $12.34 becomes ¥12 — which
/// is the right reading for "I picked the wrong country at signup". It is not
/// an FX conversion and deliberately applies no exchange rate.
int rescaleMinor(int value, {required int fromDecimals, required int toDecimals}) {
  if (fromDecimals == toDecimals) return value;

  if (toDecimals > fromDecimals) {
    return value * _pow10(toDecimals - fromDecimals);
  }

  // Narrowing precision loses a fraction, so round half away from zero rather
  // than truncating — truncation would bias every amount toward zero and make
  // a column of expenses quietly under-total.
  final divisor = _pow10(fromDecimals - toDecimals);
  final half = divisor ~/ 2;
  return value.isNegative
      ? -((-value + half) ~/ divisor)
      : (value + half) ~/ divisor;
}

int _pow10(int exponent) {
  var result = 1;
  for (var i = 0; i < exponent; i++) {
    result *= 10;
  }
  return result;
}

/// Rescales every money field in one Firestore document body.
///
/// Returns only the top-level fields that actually changed, so callers can pass
/// the result straight to `update` and leave untouched documents unwritten.
/// An empty map means the document needs no write at all.
Map<String, Object?> rescaleMoneyFields(
  Map<String, dynamic> data, {
  required String fromCurrency,
  required String toCurrency,
}) {
  final fromDecimals = currencyDecimals(fromCurrency);
  final toDecimals = currencyDecimals(toCurrency);
  if (fromDecimals == toDecimals) return const {};

  final changed = <String, Object?>{};
  for (final entry in data.entries) {
    final result = _rescale(entry.key, entry.value, fromDecimals, toDecimals);
    if (result.changed) changed[entry.key] = result.value;
  }
  return changed;
}

/// Money lives under two shapes in this schema, and both need handling:
///
///  * any key ending in `Minor` — `amountMinor`, `grossMinor`, `plannedMinor`,
///    `goalMinor`, `balanceMinor`, `unallocatedMinor` — including inside nested
///    arrays such as `deductions[]`, `ratePeriods[]` and `expectedIncomes[]`;
///  * `bucketPlans`, a `{bucketId: minorUnits}` map whose *keys* are document
///    ids, so the naming convention doesn't reach its values.
///
/// A new money field that follows the `Minor` suffix is picked up here for
/// free; one that doesn't must be added alongside `bucketPlans`.
({bool changed, Object? value}) _rescale(
  String key,
  Object? value,
  int fromDecimals,
  int toDecimals,
) {
  if (value is num && key.endsWith('Minor')) {
    return (
      changed: true,
      value: rescaleMinor(
        value.toInt(),
        fromDecimals: fromDecimals,
        toDecimals: toDecimals,
      ),
    );
  }

  if (key == 'bucketPlans' && value is Map) {
    return (
      changed: value.isNotEmpty,
      value: <String, Object?>{
        for (final entry in value.entries)
          entry.key as String: entry.value is num
              ? rescaleMinor(
                  (entry.value as num).toInt(),
                  fromDecimals: fromDecimals,
                  toDecimals: toDecimals,
                )
              : entry.value,
      },
    );
  }

  if (value is Map<String, dynamic>) {
    var changed = false;
    final rebuilt = <String, Object?>{};
    for (final entry in value.entries) {
      final result = _rescale(entry.key, entry.value, fromDecimals, toDecimals);
      changed |= result.changed;
      rebuilt[entry.key] = result.value;
    }
    return (changed: changed, value: rebuilt);
  }

  if (value is List) {
    var changed = false;
    final rebuilt = <Object?>[];
    for (final element in value) {
      // Only maps inside a list can hold named money fields; a bare list of
      // numbers has no key to match on and is left alone.
      final result = element is Map<String, dynamic>
          ? _rescale('', element, fromDecimals, toDecimals)
          : (changed: false, value: element);
      changed |= result.changed;
      rebuilt.add(result.value);
    }
    return (changed: changed, value: rebuilt);
  }

  return (changed: false, value: value);
}
