import 'package:fintrack/core/app_lock/app_lock_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('shouldBlock', () {
    test('blocks only when enabled and locked', () {
      expect(const AppLockState(enabled: true, locked: true).shouldBlock, isTrue);
      expect(const AppLockState(enabled: true, locked: false).shouldBlock, isFalse);
      expect(const AppLockState.off().shouldBlock, isFalse);
    });

    test('a stale locked flag cannot block while app lock is off', () {
      // The state that would strand a user behind a lock screen they can
      // no longer turn off.
      expect(const AppLockState(enabled: false, locked: true).shouldBlock, isFalse);
    });
  });

  group('backgrounded / resumed — the grace period', () {
    final wentAway = DateTime(2026, 7, 31, 21, 0);

    test('backgrounding alone does not lock', () {
      final state = const AppLockState(enabled: true, locked: false)
          .backgrounded(wentAway);
      expect(state.locked, isFalse, reason: 'locking is decided on resume');
      expect(state.backgroundedAt, wentAway);
    });

    test('a short trip away comes back unlocked', () {
      final state = const AppLockState(enabled: true, locked: false)
          .backgrounded(wentAway)
          .resumed(wentAway.add(const Duration(minutes: 14, seconds: 59)));
      expect(state.shouldBlock, isFalse);
    });

    test('locks once the grace period has elapsed', () {
      final state = const AppLockState(enabled: true, locked: false)
          .backgrounded(wentAway)
          .resumed(wentAway.add(appLockGracePeriod));
      expect(state.shouldBlock, isTrue);
    });

    test('resuming without having been backgrounded leaves it alone', () {
      // This is the biometric-prompt case: the OS put its own window in
      // front of us, so we never recorded a departure. Locking here would
      // re-lock the app mid-unlock and strand the user on a spinner.
      final state = const AppLockState(enabled: true, locked: false)
          .resumed(wentAway.add(const Duration(hours: 3)));
      expect(state.shouldBlock, isFalse);
    });

    test('resuming clears the clock so the next trip is measured fresh', () {
      final state = const AppLockState(enabled: true, locked: false)
          .backgrounded(wentAway)
          .resumed(wentAway.add(const Duration(minutes: 1)));
      expect(state.backgroundedAt, isNull);
    });

    test('backgrounding is a no-op when app lock is off', () {
      final state = const AppLockState.off().backgrounded(wentAway);
      expect(state.locked, isFalse);
      expect(state.enabled, isFalse);
      expect(state.backgroundedAt, isNull);
    });

    test('an already-locked app stays locked on a quick resume', () {
      final state = const AppLockState(enabled: true, locked: true)
          .backgrounded(wentAway)
          .resumed(wentAway.add(const Duration(seconds: 1)));
      expect(state.shouldBlock, isTrue);
    });
  });

  group('unlocked — successful authentication', () {
    test('opens the lock but leaves app lock enabled', () {
      final state = const AppLockState(enabled: true, locked: true).unlocked();
      expect(state.locked, isFalse);
      expect(state.enabled, isTrue, reason: 'unlocking must not turn the feature off');
      expect(state.shouldBlock, isFalse);
    });
  });

  group('withEnabled — toggling the setting', () {
    test('turning on leaves the app open, not immediately locked', () {
      // The user just authenticated to enable it; demanding it again on the
      // spot would be pure theatre.
      final state = const AppLockState.off().withEnabled(true);
      expect(state.enabled, isTrue);
      expect(state.shouldBlock, isFalse);
    });

    test('turning off clears a locked flag rather than leaving it stale', () {
      final state = const AppLockState(enabled: true, locked: true).withEnabled(false);
      expect(state.enabled, isFalse);
      expect(state.locked, isFalse);
      expect(state.shouldBlock, isFalse);
    });

    test('a full enable → background → unlock → disable cycle ends unblocked', () {
      var state = const AppLockState.off();
      state = state.withEnabled(true);
      expect(state.shouldBlock, isFalse);

      final wentAway = DateTime(2026, 7, 31, 21, 0);
      state = state.backgrounded(wentAway).resumed(wentAway.add(const Duration(hours: 1)));
      expect(state.shouldBlock, isTrue);

      state = state.unlocked();
      expect(state.shouldBlock, isFalse);

      state = state.withEnabled(false);
      expect(state.enabled, isFalse);
      expect(state.shouldBlock, isFalse);
    });
  });
}
