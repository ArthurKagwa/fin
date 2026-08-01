import 'package:fintrack/core/utils/currency.dart';
import 'package:fintrack/core/utils/money.dart';
import 'package:fintrack/core/widgets/country_picker_sheet.dart';
import 'package:fintrack/features/onboarding/presentation/currency_setup_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CurrencySetupScreen extends ConsumerStatefulWidget {
  const CurrencySetupScreen({super.key});

  @override
  ConsumerState<CurrencySetupScreen> createState() => _CurrencySetupScreenState();
}

class _CurrencySetupScreenState extends ConsumerState<CurrencySetupScreen> {
  CountryOption? _country;

  Future<void> _pickCountry() async {
    final picked = await showCountryPicker(context);
    if (picked != null) setState(() => _country = picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLoading = ref.watch(currencySetupControllerProvider).isLoading;
    final currencyCode = _country?.currencyCode;

    ref.listen(currencySetupControllerProvider, (_, next) {
      if (next is AsyncError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save: ${next.error}')),
        );
      }
    });

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(Icons.public_outlined, size: 56, color: colorScheme.primary),
              const SizedBox(height: 24),
              Text(
                'Where are you based?',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                'We use this to set your currency. '
                'You can change it later in Settings.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),
              // A searchable sheet rather than a dropdown: the list is every
              // country now, well past what a dropdown can present usefully.
              InkWell(
                onTap: _pickCountry,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Country'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _country?.name ?? 'Select your country',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: _country == null
                                ? colorScheme.onSurfaceVariant
                                : null,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_drop_down,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              if (currencyCode != null) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Currency: $currencyCode',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // A worked example makes a wrong country obvious now
                      // rather than after a month of logging — and shows
                      // whether this currency has cents at all.
                      Text(
                        'Amounts look like ${formatMoney(123456, currency: currencyCode)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 32),
              FilledButton(
                onPressed: isLoading || currencyCode == null
                    ? null
                    : () => ref.read(currencySetupControllerProvider.notifier).confirm(
                          currencyCode: currencyCode,
                          timezone: currentUtcOffsetLabel(),
                        ),
                child: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Confirm'),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
