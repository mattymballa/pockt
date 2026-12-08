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
  final String subscriptionName;
  final int paymentAmountCentavos;
  final DateTime paidAt;
  final DateTime nextDueDate;

  const SubscriptionPaymentResult({
    required this.subscriptionId,
    required this.paymentId,
    required this.subscriptionName,
    required this.paymentAmountCentavos,
    required this.paidAt,
    required this.nextDueDate,
  });
}

typedef SubscriptionExpenseHook =
    Future<void> Function(SubscriptionPaymentResult payment);

class SubscriptionService {
  static const int _maxBatchWrites = 450;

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

  String _requireValidBillingCycle(String billingCycle) {
    final normalized = SubscriptionRecord.normalizeBillingCycle(billingCycle);
    if (normalized == null) {
      throw const SubscriptionServiceException(
        'Billing cycle must be Weekly, Monthly, or Annually.',
      );
    }
    return normalized;
  }

  // TODO: Confirm multi-cycle overdue rollover behavior before changing this.
  DateTime _rollNextDueDate(DateTime currentDue, String validatedCycle) {
    switch (validatedCycle) {
      case 'Weekly':
        return currentDue.add(const Duration(days: 7));
      case 'Annually':
        final nextYear = currentDue.year + 1;
        final maxDay = DateTime(nextYear, currentDue.month + 1, 0).day;
        return DateTime(
          nextYear,
          currentDue.month,
          currentDue.day > maxDay ? maxDay : currentDue.day,
          currentDue.hour,
          currentDue.minute,
        );
      case 'Monthly':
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
      default:
        throw const SubscriptionServiceException(
          'Billing cycle must be Weekly, Monthly, or Annually.',
        );
    }
  }

  /// Streams all subscriptions for the authenticated user ordered by next due date.
  Stream<List<SubscriptionRecord>> watchSubscriptions({bool? activeOnly}) {
    Query query = _subscriptionsRef.orderBy('nextDueDate');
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
    required String subscriptionName,
    required int paymentAmountCentavos,
    required String billingCycle,
    required DateTime nextDueDate,
  }) async {
    final trimmedName = subscriptionName.trim();
    final validCycle = _requireValidBillingCycle(billingCycle);

    if (trimmedName.isEmpty) {
      throw const SubscriptionServiceException(
        'Please enter a subscription name.',
      );
    }
    if (paymentAmountCentavos <= 0) {
      throw const SubscriptionServiceException(
        'Subscription amount must be greater than zero.',
      );
    }

    try {
      final now = DateTime.now();
      final docRef = await _subscriptionsRef.add(<String, dynamic>{
        'subscriptionName': trimmedName,
        'paymentAmountCentavos': paymentAmountCentavos,
        'billingCycle': validCycle,
        'nextDueDate': Timestamp.fromDate(nextDueDate),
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
    required String subscriptionName,
    required int paymentAmountCentavos,
    required String billingCycle,
    required DateTime nextDueDate,
    required bool isActive,
    bool resetPaidForNewCycle = false,
  }) async {
    final trimmedName = subscriptionName.trim();
    final validCycle = _requireValidBillingCycle(billingCycle);

    if (trimmedName.isEmpty) {
      throw const SubscriptionServiceException(
        'Please enter a subscription name.',
      );
    }
    if (paymentAmountCentavos <= 0) {
      throw const SubscriptionServiceException(
        'Subscription amount must be greater than zero.',
      );
    }

    try {
      final docRef = _subscriptionsRef.doc(subscriptionId);
      final updates = <String, dynamic>{
        'subscriptionName': trimmedName,
        'paymentAmountCentavos': paymentAmountCentavos,
        'billingCycle': validCycle,
        'nextDueDate': Timestamp.fromDate(nextDueDate),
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

  /// Records a subscription payment in a transaction, sets isPaid = true for the
  /// settled cycle, and rolls nextDueDate forward to the next billing cycle.
  ///
  /// Note: Expense integration via [onPaymentRecorded] is held off until Joriz
  /// adds custom expense ID support in ExpenseService.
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
        final isPaid = data['isPaid'] as bool? ?? false;

        if (!isActive) {
          throw const SubscriptionServiceException(
            'Cannot record payment for an inactive subscription.',
          );
        }

        final rawDue =
            (data['nextDueDate'] ?? data['nextBillingDate']) as Timestamp?;
        final currentDue = rawDue?.toDate() ?? DateTime.now();
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final dueDay = DateTime(
          currentDue.year,
          currentDue.month,
          currentDue.day,
        );

        if (isPaid && dueDay.isAfter(today)) {
          throw const SubscriptionServiceException(
            'This subscription is already marked as paid for the current cycle.',
          );
        }

        final subscriptionName =
            ((data['subscriptionName'] ?? data['serviceName']) as String? ?? '')
                .trim();
        final paymentAmountCentavos =
            ((data['paymentAmountCentavos'] ?? data['amountCentavos']) as num?)
                ?.toInt() ??
            0;
        final validCycle = _requireValidBillingCycle(
          (data['billingCycle'] as String? ?? '').trim(),
        );
        final nextDue = _rollNextDueDate(currentDue, validCycle);
        final effectivePaidAt = paidAt ?? now;

        final paymentDocRef = _paymentsRef(subscriptionId).doc();
        transaction.set(paymentDocRef, <String, dynamic>{
          'amountCentavos': paymentAmountCentavos,
          'paidAt': Timestamp.fromDate(effectivePaidAt),
          'createdAt': Timestamp.fromDate(now),
        });

        transaction.update(subDocRef, <String, dynamic>{
          'isPaid': true,
          'nextDueDate': Timestamp.fromDate(nextDue),
          'lastPaidAt': Timestamp.fromDate(effectivePaidAt),
          'updatedAt': Timestamp.fromDate(now),
        });

        return SubscriptionPaymentResult(
          subscriptionId: subscriptionId,
          paymentId: paymentDocRef.id,
          subscriptionName: subscriptionName,
          paymentAmountCentavos: paymentAmountCentavos,
          paidAt: effectivePaidAt,
          nextDueDate: nextDue,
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

  /// Deletes a subscription and its payment subcollection documents safely
  /// within Firestore's 500-write batch limit.
  Future<void> deleteSubscription(String subscriptionId) async {
    try {
      final paymentsSnapshot = await _paymentsRef(subscriptionId).get();
      final refsToDelete = <DocumentReference>[
        for (final doc in paymentsSnapshot.docs) doc.reference,
        _subscriptionsRef.doc(subscriptionId),
      ];

      for (int i = 0; i < refsToDelete.length; i += _maxBatchWrites) {
        final batch = _db.batch();
        final end = (i + _maxBatchWrites < refsToDelete.length)
            ? i + _maxBatchWrites
            : refsToDelete.length;
        for (int j = i; j < end; j++) {
          batch.delete(refsToDelete[j]);
        }
        await batch.commit();
      }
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
