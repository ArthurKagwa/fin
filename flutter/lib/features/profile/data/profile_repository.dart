import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fintrack/core/providers/firebase_providers.dart';
import 'package:fintrack/features/auth/data/auth_repository.dart';
import 'package:fintrack/features/profile/application/user_profile.dart';
import 'package:fintrack/features/profile/data/currency_migration.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'profile_repository.g.dart';

abstract class ProfileRepository {
  Stream<UserProfile?> watchProfile();
  Future<void> setCurrency({required String currencyCode, required String timezone});

  /// Switches an already-chosen currency, rescaling every stored amount so the
  /// values the user sees are preserved (see [CurrencyMigration]). No-op when
  /// [currencyCode] is the one already set.
  Future<void> changeCurrency({required String currencyCode});

  /// Sets the evening reminder time, or clears it when both are null.
  Future<void> setReminder({int? hour, int? minute});
}

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository(this._firestore, this._uid);

  final FirebaseFirestore _firestore;
  final String _uid;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _firestore.collection('users').doc(_uid);

  @override
  Stream<UserProfile?> watchProfile() {
    return _doc.snapshots().map((snapshot) {
      final data = snapshot.data();
      if (data == null || data['currencyCode'] == null) return null;
      return UserProfile(
        currencyCode: data['currencyCode'] as String,
        timezone: data['timezone'] as String,
        currencySetAt: (data['currencySetAt'] as Timestamp).toDate(),
        unallocatedMinor: (data['unallocatedMinor'] as num?)?.toInt() ?? 0,
        reminderHour: (data['reminderHour'] as num?)?.toInt(),
        reminderMinute: (data['reminderMinute'] as num?)?.toInt(),
      );
    });
  }

  @override
  Future<void> setCurrency({required String currencyCode, required String timezone}) {
    return _doc.set({
      'currencyCode': currencyCode,
      'timezone': timezone,
      'currencySetAt': Timestamp.now(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> changeCurrency({required String currencyCode}) async {
    final snapshot = await _doc.get();
    final current = snapshot.data()?['currencyCode'] as String?;
    if (current == null) {
      throw StateError('changeCurrency before the currency was ever set');
    }
    if (current == currencyCode) return;

    // Data first, code second. If this fails partway the amounts are still
    // read under the old currency, which is the recoverable direction —
    // flipping the code first would misrender every unmigrated document.
    await CurrencyMigration(_firestore, _uid)
        .rescale(fromCurrency: current, toCurrency: currencyCode);

    await _doc.set({
      'currencyCode': currencyCode,
      'currencySetAt': Timestamp.now(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> setReminder({int? hour, int? minute}) {
    return _doc.set({
      'reminderHour': hour,
      'reminderMinute': minute,
    }, SetOptions(merge: true));
  }
}

@Riverpod(keepAlive: true)
ProfileRepository profileRepository(Ref ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw StateError('profileRepository read while signed out');
  return FirestoreProfileRepository(ref.watch(firebaseFirestoreProvider), uid);
}

@Riverpod(keepAlive: true)
Stream<UserProfile?> userProfile(Ref ref) =>
    ref.watch(profileRepositoryProvider).watchProfile();

@Riverpod(keepAlive: true)
String currencyCode(Ref ref) =>
    ref.watch(userProfileProvider).asData?.value?.currencyCode ?? 'USD';

@Riverpod(keepAlive: true)
int unallocatedMinor(Ref ref) =>
    ref.watch(userProfileProvider).asData?.value?.unallocatedMinor ?? 0;
