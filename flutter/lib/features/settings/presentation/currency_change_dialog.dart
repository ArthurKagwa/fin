import 'package:fintrack/core/utils/currency.dart';
import 'package:fintrack/core/utils/currency_rescale.dart';
import 'package:fintrack/core/utils/money.dart';
import 'package:fintrack/core/widgets/country_picker_sheet.dart';
import 'package:fintrack/features/settings/presentation/currency_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Picks a country, confirms the consequences, then migrates.
///
/// The confirmation is not boilerplate: when the two currencies have different
/// decimal places every stored amount is rewritten, so the dialog shows what
/// one real amount becomes rather than describing it in the abstract.
Future<void> showCurrencyChangeFlow(
  BuildContext context,
  WidgetRef ref,
  String currentCurrency,
) async {
  final picked = await showCountryPicker(context);
  if (picked == null || !context.mounted) return;

  final next = picked.currencyCode;
  if (next == currentCurrency) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => _ConfirmDialog(from: currentCurrency, to: next),
  );
  if (confirmed != true || !context.mounted) return;

  await ref.read(currencyControllerProvider.notifier).change(next);
  if (!context.mounted) return;

  final state = ref.read(currencyControllerProvider);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        state is AsyncError
            ? 'Could not change currency: ${state.error}'
            : 'Currency changed to $next.',
      ),
    ),
  );
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({required this.from, required this.to});

  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rescales = currencyDecimals(from) != currencyDecimals(to);

    // A real amount from the middle of the range: enough digits that a
    // decimal-place change is unmistakable.
    const sampleMinor = 123456;
    final before = formatMoney(sampleMinor, currency: from);
    final after = formatMoney(
      rescaleMinor(
        sampleMinor,
        fromDecimals: currencyDecimals(from),
        toDecimals: currencyDecimals(to),
      ),
      currency: to,
    );

    return AlertDialog(
      title: Text('Change to $to?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rescales
                ? 'Your amounts keep their value but are rewritten to '
                    "$to's precision. This affects every expense, income, "
                    'bucket and plan.'
                : 'Your amounts are unchanged — $from and $to use the same '
                    'precision. Only the symbol changes.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$before  →  $after',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
          ),
          if (rescales) ...[
            const SizedBox(height: 12),
            Text(
              'No exchange rate is applied.',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Change'),
        ),
      ],
    );
  }
}
