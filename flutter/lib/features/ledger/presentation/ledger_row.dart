import 'package:fintrack/core/utils/money.dart';
import 'package:fintrack/features/ledger/application/ledger_entry.dart';
import 'package:flutter/material.dart';

/// One ledger line: direction, what it was, and a signed amount.
class LedgerRow extends StatelessWidget {
  const LedgerRow({required this.entry, required this.currency, super.key});

  final LedgerEntry entry;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isIn = entry.isMoneyIn;
    // Direction is carried three ways — icon, arrow glyph and colour — so it
    // survives both colour-blindness and a glance.
    final accent = isIn ? colorScheme.primary : colorScheme.error;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isIn ? Icons.south_west : Icons.north_east,
              size: 20,
              color: accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                if (entry.subtitle != null)
                  Text(
                    '${entry.subtitle} · ${relativeDate(entry.occurredOn)}',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${isIn ? '+' : '−'}${formatMoney(entry.amountMinor, currency: currency)}',
            style: theme.textTheme.titleMedium?.copyWith(color: accent),
          ),
        ],
      ),
    );
  }
}
