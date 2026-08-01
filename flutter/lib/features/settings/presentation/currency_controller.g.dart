// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'currency_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Drives the currency row in Settings. Separate from `CurrencySetupController`
/// because that one writes a first-time value while this one migrates data
/// that already exists.

@ProviderFor(CurrencyController)
final currencyControllerProvider = CurrencyControllerProvider._();

/// Drives the currency row in Settings. Separate from `CurrencySetupController`
/// because that one writes a first-time value while this one migrates data
/// that already exists.
final class CurrencyControllerProvider
    extends $NotifierProvider<CurrencyController, AsyncValue<void>> {
  /// Drives the currency row in Settings. Separate from `CurrencySetupController`
  /// because that one writes a first-time value while this one migrates data
  /// that already exists.
  CurrencyControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currencyControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currencyControllerHash();

  @$internal
  @override
  CurrencyController create() => CurrencyController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<void> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<void>>(value),
    );
  }
}

String _$currencyControllerHash() =>
    r'3ebb48d6c650e82eb315bac4d1b3065bdc7f3af4';

/// Drives the currency row in Settings. Separate from `CurrencySetupController`
/// because that one writes a first-time value while this one migrates data
/// that already exists.

abstract class _$CurrencyController extends $Notifier<AsyncValue<void>> {
  AsyncValue<void> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<void>, AsyncValue<void>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<void>, AsyncValue<void>>,
              AsyncValue<void>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
