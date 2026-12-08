import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../subscription_payment.dart';
import '../subscription_record.dart';

class SubscriptionServiceException implements Exception {
  final String message;
  const SubscriptionServiceException(this.message);

  @override
  String toString() => message;
}

class SubscriptionPaymentResult {
  final String subscriptionId;
  final String paymentId;
  final String serviceName;
  final int amountCentavos;
  final DateTime paidAt;
  final DateTime nextBillingDate;

  const SubscriptionPaymentResult({
    required this.subscriptionId,
    required this.paymentId,
    required this.serviceName,
    required this.amountCentavos,
    required this.paidAt,
    required this.nextBillingDate,
  });
}

typedef SubscriptionExpenseHook =
    Future<void> Function(SubscriptionPaymentResult payment);

class SubscriptionService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  SubscriptionService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('User is not authenticated.');
    }
    return user.uid;
  }

  CollectionReference get _subscriptionsRef {
    return _db.collection('users').doc(_uid).collection('subscriptions');
  }

  CollectionReference _paymentsRef(String subscriptionId) {
    return _subscriptionsRef.doc(subscriptionId).collection('payments');
  }

  DateTime _rollNextBillingDate(DateTime currentDue, String billingCycle) {
    switch (billingCycle.trim().toLowerCase()) {
      case 'weekly':
        return currentDue.add(const Duration(days: 7));
      case 'annually':
      case 'yearly':
        final nextYear = currentDue.year + 1;
        final maxDay = DateTime(nextYear, currentDue.month + 1, 0).day;
        return DateTime(
          nextYear,
          currentDue.month,
          currentDue.day > maxDay ? maxDay : currentDue.day,
          currentDue.hour,
          currentDue.minute,
        );
      case 'monthly':
      default:
        final totalMonths = (currentDue.year * 12 + (currentDue.month - 1)) + 1;
        final nextYear = totalMonths ~/ 12;
        final nextMonth = (totalMonths % 12) + 1;
        final maxDay = DateTime(nextYear, nextMonth + 1, 0).day;
        return DateTime(
          nextYear,
          nextMonth,
          currentDue.day > maxDay ? maxDay : currentDue.day,
          currentDue.hour,
          currentDue.minute,
        );
    }
  }

  /// Streams all subscriptions for the authenticated user ordered by next billing date.
  Stream<List<SubscriptionRecord>> watchSubscriptions({bool? activeOnly}) {
    Query query = _subscriptionsRef.orderBy('nextBillingDate');
    if (activeOnly == true) {
      query = query.where('isActive', isEqualTo: true);
    }
    return query.snapshots().map(
      (snapshot) =>
          snapshot.docs.map(SubscriptionRecord.fromFirestore).toList(),
    );
  }

  /// Fetches a single subscription by ID.
  Future<SubscriptionRecord?> getSubscriptionById(String subscriptionId) async {
    try {
      final doc = await _subscriptionsRef.doc(subscriptionId).get();
      if (!doc.exists) return null;
      return SubscriptionRecord.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw SubscriptionServiceException(_mapFirestoreError(e));
    }
  }

  /// Creates a new subscription under users/{uid}/subscriptions.
  Future<String> createSubscription({
    required String serviceName,
    required int amountCentavos,
    required String billingCycle,
    required DateTime nextBillingDate,
  }) async {
    final trimmedName = serviceName.trim();
    final trimmedCycle = billingCycle.trim();

    if (trimmedName.isEmpty) {
      throw const SubscriptionServiceException(
        'Please enter a subscription name.',
      );
    }
    if (trimmedCycle.isEmpty) {
      throw const SubscriptionServiceException(
        'Please select or enter a billing cycle.',
      );
    }
    if (amountCentavos <= 0) {
      throw const SubscriptionServiceException(
        'Subscription amount must be greater than zero.',
      );
    }

    try {
      final now = DateTime.now();
      final docRef = await _subscriptionsRef.add(<String, dynamic>{
        'serviceName': trimmedName,
        'amountCentavos': amountCentavos,
        'billingCycle': trimmedCycle,
        'nextBillingDate': Timestamp.fromDate(nextBillingDate),
        'isActive': true,
        'isPaid': false,
        'lastPaidAt': null,
        'createdAt': Timestamp.fromDate(now),
        'updatedAt': null,
      });
      return docRef.id;
    } on FirebaseException catch (e) {
      throw SubscriptionServiceException(_mapFirestoreError(e));
    }
  }

  /// Updates subscription details, billing cycle/date, or active status.
  Future<void> updateSubscription({
    required String subscriptionId,
    required String serviceName,
    required int amountCentavos,
    required String billingCycle,
    required DateTime nextBillingDate,
    required bool isActive,
    bool resetPaidForNewCycle = false,
  }) async {
    final trimmedName = serviceName.trim();
    final trimmedCycle = billingCycle.trim();

    if (trimmedName.isEmpty) {
      throw const SubscriptionServiceException(
        'Please enter a subscription name.',
      );
    }
    if (trimmedCycle.isEmpty) {
      throw const SubscriptionServiceException(
        'Please select or enter a billing cycle.',
      );
    }
    if (amountCentavos <= 0) {
      throw const SubscriptionServiceException(
        'Subscription amount must be greater than zero.',
      );
    }

    try {
      final docRef = _subscriptionsRef.doc(subscriptionId);
      final updates = <String, dynamic>{
        'serviceName': trimmedName,
        'amountCentavos': amountCentavos,
        'billingCycle': trimmedCycle,
        'nextBillingDate': Timestamp.fromDate(nextBillingDate),
        'isActive': isActive,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      };
      if (resetPaidForNewCycle) {
        updates['isPaid'] = false;
      }
      await docRef.update(updates);
    } on FirebaseException catch (e) {
      throw SubscriptionServiceException(_mapFirestoreError(e));
    }
  }

  /// Marks a subscription as cancelled/inactive.
  Future<void> cancelSubscription(String subscriptionId) async {
    try {
      await _subscriptionsRef.doc(subscriptionId).update(<String, dynamic>{
        'isActive': false,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } on FirebaseException catch (e) {
      throw SubscriptionServiceException(_mapFirestoreError(e));
    }
  }

  /// Records a subscription payment in a transaction and rolls nextBillingDate forward.
  /// Optional [onPaymentRecorded] lets Joriz hook expense creation later once ready.
  Future<SubscriptionPaymentResult> markSubscriptionPaid({
    required String subscriptionId,
    DateTime? paidAt,
    SubscriptionExpenseHook? onPaymentRecorded,
  }) async {
    try {
      final result = await _db.runTransaction<SubscriptionPaymentResult>((
        transaction,
      ) async {
        final subDocRef = _subscriptionsRef.doc(subscriptionId);
        final snapshot = await transaction.get(subDocRef);

        if (!snapshot.exists) {
          throw const SubscriptionServiceException(
            'Subscription was not found.',
          );
        }

        final data =
            (snapshot.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
        final isActive = data['isActive'] as bool? ?? true;

        if (!isActive) {
          throw const SubscriptionServiceException(
            'Cannot record payment for an inactive subscription.',
          );
        }

        final serviceName = (data['serviceName'] as String? ?? '').trim();
        final amountCentavos = (data['amountCentavos'] as num?)?.toInt() ?? 0;
        final billingCycle = (data['billingCycle'] as String? ?? 'Monthly')
            .trim();
        final rawDue = data['nextBillingDate'];
        final currentDue = rawDue is Timestamp
            ? rawDue.toDate()
            : DateTime.now();
        final nextDue = _rollNextBillingDate(currentDue, billingCycle);
        final now = DateTime.now();
        final effectivePaidAt = paidAt ?? now;

        final paymentDocRef = _paymentsRef(subscriptionId).doc();
        transaction.set(paymentDocRef, <String, dynamic>{
          'amountCentavos': amountCentavos,
          'paidAt': Timestamp.fromDate(effectivePaidAt),
          'createdAt': Timestamp.fromDate(now),
        });

        transaction.update(subDocRef, <String, dynamic>{
          'isPaid': false,
          'nextBillingDate': Timestamp.fromDate(nextDue),
          'lastPaidAt': Timestamp.fromDate(effectivePaidAt),
          'updatedAt': Timestamp.fromDate(now),
        });

        return SubscriptionPaymentResult(
          subscriptionId: subscriptionId,
          paymentId: paymentDocRef.id,
          serviceName: serviceName,
          amountCentavos: amountCentavos,
          paidAt: effectivePaidAt,
          nextBillingDate: nextDue,
        );
      });

      if (onPaymentRecorded != null) {
        await onPaymentRecorded(result);
      }

      return result;
    } on SubscriptionServiceException {
      rethrow;
    } on FirebaseException catch (e) {
      throw SubscriptionServiceException(_mapFirestoreError(e));
    }
  }

  /// Streams payment history for a specific subscription.
  Stream<List<SubscriptionPayment>> watchPayments(String subscriptionId) {
    return _paymentsRef(subscriptionId)
        .orderBy('paidAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map(SubscriptionPayment.fromFirestore).toList(),
        );
  }

  /// Deletes a subscription and its payment subcollection documents.
  Future<void> deleteSubscription(String subscriptionId) async {
    try {
      final paymentsSnapshot = await _paymentsRef(subscriptionId).get();
      final batch = _db.batch();

      for (final doc in paymentsSnapshot.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(_subscriptionsRef.doc(subscriptionId));

      await batch.commit();
    } on FirebaseException catch (e) {
      throw SubscriptionServiceException(_mapFirestoreError(e));
    }
  }

  String _mapFirestoreError(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'You do not have permission to access these subscriptions.';
      case 'unavailable':
        return 'Network unavailable. Please check your connection and try again.';
      case 'not-found':
        return 'The requested subscription could not be found.';
      default:
        return 'Unable to process your subscription request. Please try again.';
    }
  }
}
