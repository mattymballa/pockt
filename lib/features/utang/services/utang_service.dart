import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utang_payment.dart';
import '../utang_record.dart';

class UtangServiceException implements Exception {
  final String message;
  const UtangServiceException(this.message);

  @override
  String toString() => message;
}

class UtangService {
  static const int _maxBatchWrites = 450;

  static const String typeBorrowed = 'Borrowed';
  static const String typeLent = 'Lent';

  static const String statusPending = 'Pending';
  static const String statusPartiallyPaid = 'Partially Paid';
  static const String statusPaid = 'Paid';

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  UtangService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('User is not authenticated.');
    }
    return user.uid;
  }

  CollectionReference get _utangRef {
    return _db.collection('users').doc(_uid).collection('utang');
  }

  CollectionReference _paymentsRef(String utangId) {
    return _utangRef.doc(utangId).collection('payments');
  }

  String _computeStatus({
    required int totalAmountCentavos,
    required int outstandingBalanceCentavos,
  }) {
    if (outstandingBalanceCentavos <= 0) {
      return statusPaid;
    }
    if (outstandingBalanceCentavos < totalAmountCentavos) {
      return statusPartiallyPaid;
    }
    return statusPending;
  }

  void _validateTransactionType(String transactionType) {
    if (transactionType != typeBorrowed && transactionType != typeLent) {
      throw const UtangServiceException(
        'Transaction type must be either Borrowed or Lent.',
      );
    }
  }

  /// Streams all utang records for the current user ordered by creation date.
  Stream<List<UtangRecord>> watchUtangRecords({String? transactionType}) {
    Query query = _utangRef.orderBy('createdAt', descending: true);
    if (transactionType != null && transactionType.isNotEmpty) {
      _validateTransactionType(transactionType);
      query = query.where('transactionType', isEqualTo: transactionType);
    }
    return query.snapshots().map(
      (snapshot) => snapshot.docs.map(UtangRecord.fromFirestore).toList(),
    );
  }

  /// Fetches a single utang record by ID.
  Future<UtangRecord?> getUtangById(String utangId) async {
    try {
      final doc = await _utangRef.doc(utangId).get();
      if (!doc.exists) return null;
      return UtangRecord.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw UtangServiceException(_mapFirestoreError(e));
    }
  }

  /// Creates a new utang record under users/{uid}/utang.
  Future<String> createUtang({
    required String personName,
    required String transactionType,
    required int totalAmountCentavos,
    String? description,
    DateTime? dueDate,
  }) async {
    final trimmedName = personName.trim();
    if (trimmedName.isEmpty) {
      throw const UtangServiceException('Please enter a person name.');
    }
    _validateTransactionType(transactionType);
    if (totalAmountCentavos <= 0) {
      throw const UtangServiceException(
        'Total amount must be greater than zero.',
      );
    }

    final trimmedDesc = description?.trim();
    final cleanDesc = (trimmedDesc == null || trimmedDesc.isEmpty)
        ? null
        : trimmedDesc;

    try {
      final now = DateTime.now();
      final docRef = await _utangRef.add(<String, dynamic>{
        'personName': trimmedName,
        'transactionType': transactionType,
        'description': cleanDesc,
        'totalAmountCentavos': totalAmountCentavos,
        'outstandingBalanceCentavos': totalAmountCentavos,
        'dueDate': dueDate != null ? Timestamp.fromDate(dueDate) : null,
        'status': statusPending,
        'createdAt': Timestamp.fromDate(now),
        'updatedAt': null,
      });
      return docRef.id;
    } on FirebaseException catch (e) {
      throw UtangServiceException(_mapFirestoreError(e));
    }
  }

  /// Updates an active (unsettled) utang record while keeping paid amounts intact.
  /// Already-paid records cannot be edited to preserve historical payment integrity.
  Future<void> updateUtang({
    required String utangId,
    required String personName,
    required String transactionType,
    required int totalAmountCentavos,
    String? description,
    DateTime? dueDate,
  }) async {
    final trimmedName = personName.trim();
    if (trimmedName.isEmpty) {
      throw const UtangServiceException('Please enter a person name.');
    }
    _validateTransactionType(transactionType);
    if (totalAmountCentavos <= 0) {
      throw const UtangServiceException(
        'Total amount must be greater than zero.',
      );
    }

    final trimmedDesc = description?.trim();
    final cleanDesc = (trimmedDesc == null || trimmedDesc.isEmpty)
        ? null
        : trimmedDesc;

    try {
      await _db.runTransaction<void>((transaction) async {
        final docRef = _utangRef.doc(utangId);
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          throw const UtangServiceException('Utang record was not found.');
        }

        final data =
            (snapshot.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
        final oldTotal = (data['totalAmountCentavos'] as num?)?.toInt() ?? 0;
        final oldOutstanding =
            (data['outstandingBalanceCentavos'] as num?)?.toInt() ?? oldTotal;
        final currentStatus = (data['status'] as String? ?? '').trim();

        if (currentStatus == statusPaid || oldOutstanding <= 0) {
          throw const UtangServiceException(
            'Paid utang records cannot be edited.',
          );
        }

        final paidSoFar = (oldTotal - oldOutstanding).clamp(0, oldTotal);

        if (totalAmountCentavos < paidSoFar) {
          throw const UtangServiceException(
            'New total cannot be less than the amount already paid.',
          );
        }

        final nextOutstanding = (totalAmountCentavos - paidSoFar).clamp(
          0,
          totalAmountCentavos,
        );
        final nextStatus = _computeStatus(
          totalAmountCentavos: totalAmountCentavos,
          outstandingBalanceCentavos: nextOutstanding,
        );

        transaction.update(docRef, <String, dynamic>{
          'personName': trimmedName,
          'transactionType': transactionType,
          'description': cleanDesc,
          'totalAmountCentavos': totalAmountCentavos,
          'outstandingBalanceCentavos': nextOutstanding,
          'dueDate': dueDate != null ? Timestamp.fromDate(dueDate) : null,
          'status': nextStatus,
          'updatedAt': Timestamp.fromDate(DateTime.now()),
        });
      });
    } on UtangServiceException {
      rethrow;
    } on FirebaseException catch (e) {
      throw UtangServiceException(_mapFirestoreError(e));
    }
  }

  /// Atomically records a payment against a utang record and updates balance & status.
  /// Returns the updated status ('Pending', 'Partially Paid', or 'Paid').
  Future<String> recordPayment({
    required String utangId,
    required int amountCentavos,
    DateTime? paidAt,
  }) async {
    if (amountCentavos <= 0) {
      throw const UtangServiceException(
        'Payment amount must be greater than zero.',
      );
    }

    try {
      return await _db.runTransaction<String>((transaction) async {
        final utangDocRef = _utangRef.doc(utangId);
        final snapshot = await transaction.get(utangDocRef);
        if (!snapshot.exists) {
          throw const UtangServiceException('Utang record was not found.');
        }

        final data =
            (snapshot.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
        final totalAmount = (data['totalAmountCentavos'] as num?)?.toInt() ?? 0;
        final outstanding =
            (data['outstandingBalanceCentavos'] as num?)?.toInt() ?? 0;

        if (outstanding <= 0) {
          throw const UtangServiceException(
            'This utang record is already fully paid.',
          );
        }
        if (amountCentavos > outstanding) {
          throw const UtangServiceException(
            'Payment cannot exceed the outstanding balance.',
          );
        }

        final nextOutstanding = outstanding - amountCentavos;
        final nextStatus = _computeStatus(
          totalAmountCentavos: totalAmount,
          outstandingBalanceCentavos: nextOutstanding,
        );
        final now = DateTime.now();

        final paymentDocRef = _paymentsRef(utangId).doc();
        transaction.set(paymentDocRef, <String, dynamic>{
          'amountCentavos': amountCentavos,
          'paidAt': Timestamp.fromDate(paidAt ?? now),
          'createdAt': Timestamp.fromDate(now),
        });

        transaction.update(utangDocRef, <String, dynamic>{
          'outstandingBalanceCentavos': nextOutstanding,
          'status': nextStatus,
          'updatedAt': Timestamp.fromDate(now),
        });

        return nextStatus;
      });
    } on UtangServiceException {
      rethrow;
    } on FirebaseException catch (e) {
      throw UtangServiceException(_mapFirestoreError(e));
    }
  }

  /// Streams payments for a specific utang record ordered by paidAt descending.
  Stream<List<UtangPayment>> watchPayments(String utangId) {
    return _paymentsRef(utangId)
        .orderBy('paidAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(UtangPayment.fromFirestore).toList(),
        );
  }

  /// Deletes a utang record and all payments under its subcollection safely
  /// within Firestore's 500-write batch limit.
  Future<void> deleteUtang(String utangId) async {
    try {
      final paymentsSnapshot = await _paymentsRef(utangId).get();
      final refsToDelete = <DocumentReference>[
        for (final doc in paymentsSnapshot.docs) doc.reference,
        _utangRef.doc(utangId),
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
      throw UtangServiceException(_mapFirestoreError(e));
    }
  }

  String _mapFirestoreError(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'You do not have permission to access these utang records.';
      case 'unavailable':
        return 'Network unavailable. Please check your connection and try again.';
      case 'not-found':
        return 'The requested utang record could not be found.';
      default:
        return 'Unable to process your utang request. Please try again.';
    }
  }
}
