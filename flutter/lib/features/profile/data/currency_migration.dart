import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fintrack/core/utils/currency_rescale.dart';

/// Rewrites every stored minor-unit amount when the user changes currency.
///
/// Only runs when the two currencies differ in decimal places; a USD → GBP
/// move (both two-decimal) leaves the data completely untouched.
class CurrencyMigration {
  CurrencyMigration(this._firestore, this._uid);

  final FirebaseFirestore _firestore;
  final String _uid;

  /// Every subcollection under `users/{uid}` that can hold money. Kept as an
  /// explicit list for the same reason `AuthRepository` keeps one: the client
  /// SDK cannot enumerate subcollections, so a new feature's collection has to
  /// be added here or its amounts silently keep the old currency's scale.
  ///
  /// `occurrenceStatuses` is deliberately absent — it stores only a status and
  /// a due date.
  static const _moneyCollections = [
    'buckets',
    'expenses',
    'incomeEvents',
    'recurringPayments',
    'monthlyPlans',
    'allocations',
  ];

  DocumentReference<Map<String, dynamic>> get _userDoc =>
      _firestore.collection('users').doc(_uid);

  Future<void> rescale({
    required String fromCurrency,
    required String toCurrency,
  }) async {
    // The profile document itself carries `unallocatedMinor`.
    final profile = await _userDoc.get();
    final profileData = profile.data();
    if (profileData != null) {
      final changes = rescaleMoneyFields(
        profileData,
        fromCurrency: fromCurrency,
        toCurrency: toCurrency,
      );
      if (changes.isNotEmpty) await _userDoc.update(changes);
    }

    for (final name in _moneyCollections) {
      await _rescaleCollection(
        _userDoc.collection(name),
        fromCurrency: fromCurrency,
        toCurrency: toCurrency,
      );
    }
  }

  Future<void> _rescaleCollection(
    CollectionReference<Map<String, dynamic>> collection, {
    required String fromCurrency,
    required String toCurrency,
  }) async {
    // Paged so this works on a collection of any size, and batched so a
    // hundred expenses cost one round trip rather than a hundred. A batch
    // tops out at 500 writes, so the page stays under it.
    const pageSize = 300;
    DocumentSnapshot<Map<String, dynamic>>? cursor;

    while (true) {
      var query = collection.orderBy(FieldPath.documentId).limit(pageSize);
      if (cursor != null) query = query.startAfterDocument(cursor);

      final snapshot = await query.get();
      if (snapshot.docs.isEmpty) return;

      final batch = _firestore.batch();
      var writes = 0;
      for (final doc in snapshot.docs) {
        final changes = rescaleMoneyFields(
          doc.data(),
          fromCurrency: fromCurrency,
          toCurrency: toCurrency,
        );
        if (changes.isEmpty) continue;
        batch.update(doc.reference, changes);
        writes++;
      }
      if (writes > 0) await batch.commit();

      if (snapshot.docs.length < pageSize) return;
      cursor = snapshot.docs.last;
    }
  }
}
