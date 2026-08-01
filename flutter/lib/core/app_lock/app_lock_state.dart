/// How long the app may sit in the background before it demands proof again.
///
/// Re-locking the instant the app loses focus was hostile in practice: every
/// biometric prompt, permission dialog and notification shade pull counts as
/// leaving the foreground, so a quick glance at another app meant another
/// fingerprint.
const appLockGracePeriod = Duration(minutes: 15);

/// Whether app lock is turned on, and whether it's currently holding the
/// app shut.
///
/// Pure — no plugin, no storage, no clock — so the transition rules below are
/// unit-testable without a device that can actually prompt for a fingerprint.
/// Callers pass `now` in rather than the state reading it.
class AppLockState {
  const AppLockState({
    required this.enabled,
    required this.locked,
    this.backgroundedAt,
  });

  /// App lock is off entirely.
  const AppLockState.off()
      : enabled = false,
        locked = false,
        backgroundedAt = null;

  final bool enabled;

  /// Whether the lock screen should be showing right now. Meaningless when
  /// [enabled] is false — [shouldBlock] is what callers should read.
  final bool locked;

  /// When the app last went to the background, or null if it's never left the
  /// foreground since unlocking. Drives the [appLockGracePeriod] check.
  final DateTime? backgroundedAt;

  /// The single question the router asks: hide everything behind the lock
  /// screen, or not?
  bool get shouldBlock => enabled && locked;

  /// Starts the grace-period clock. Deliberately does *not* lock — locking is
  /// decided on the way back in, by [resumed].
  AppLockState backgrounded(DateTime now) => enabled
      ? AppLockState(enabled: true, locked: locked, backgroundedAt: now)
      : this;

  /// Locks only if the app was away for longer than [appLockGracePeriod].
  ///
  /// A null [backgroundedAt] means we never saw the app leave — which is what
  /// happens when the biometric prompt itself is the thing in front of us — so
  /// it stays unlocked rather than deadlocking mid-authentication.
  AppLockState resumed(DateTime now) {
    if (!enabled) return this;
    final since = backgroundedAt;
    if (since == null) return this;
    final expired = now.difference(since) >= appLockGracePeriod;
    return AppLockState(
      enabled: true,
      locked: locked || expired,
      backgroundedAt: null,
    );
  }

  /// A successful authenticate() opens it and clears any pending clock.
  AppLockState unlocked() => AppLockState(enabled: enabled, locked: false);

  /// Turning app lock on leaves it open — the user just proved who they are
  /// to enable it, so immediately demanding it again would be theatre.
  /// Turning it off clears the locked flag too, so a stale `locked: true`
  /// can't strand the user behind a lock screen that's no longer enabled.
  AppLockState withEnabled(bool value) =>
      AppLockState(enabled: value, locked: false);
}
