import 'package:fintrack/features/profile/data/profile_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'currency_controller.g.dart';

/// Drives the currency row in Settings. Separate from `CurrencySetupController`
/// because that one writes a first-time value while this one migrates data
/// that already exists.
@riverpod
class CurrencyController extends _$CurrencyController {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<void> change(String currencyCode) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(profileRepositoryProvider).changeCurrency(
            currencyCode: currencyCode,
          ),
    );
  }
}
