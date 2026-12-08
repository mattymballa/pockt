import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../savings_contribution.dart';
import '../savings_goal.dart';

class SavingsServiceException implements Exception {
  final String message;
  const SavingsServiceException(this.message);

  @override
  String toString() => message;
}

class SavingsService {
  static const int _maxBatchWrites = 450;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  SavingsService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('User is not authenticated.');
    }
    return user.uid;
  }

  CollectionReference get _goalsRef {
    return _db.collection('users').doc(_uid).collection('savingsGoals');
  }

  CollectionReference _contributionsRef(String goalId) {
    return _goalsRef.doc(goalId).collection('contributions');
  }

  /// Streams all savings goals for the authenticated user ordered by creation date.
  Stream<List<SavingsGoal>> watchSavingsGoals() {
    return _goalsRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(SavingsGoal.fromFirestore).toList(),
        );
  }

  /// Fetches a single savings goal by ID.
  Future<SavingsGoal?> getSavingsGoalById(String goalId) async {
    try {
      final doc = await _goalsRef.doc(goalId).get();
      if (!doc.exists) return null;
      return SavingsGoal.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw SavingsServiceException(_mapFirestoreError(e));
    }
  }

  /// Creates a new savings goal under users/{uid}/savingsGoals.
  Future<String> createSavingsGoal({
    required String goalName,
    required int targetAmountCentavos,
    DateTime? deadline,
  }) async {
    final trimmedName = goalName.trim();
    if (trimmedName.isEmpty) {
      throw const SavingsServiceException('Please enter a savings goal name.');
    }
    if (targetAmountCentavos <= 0) {
      throw const SavingsServiceException(
        'Target amount must be greater than zero.',
      );
    }

    try {
      final now = DateTime.now();
      final docRef = await _goalsRef.add(<String, dynamic>{
        'goalName': trimmedName,
        'targetAmountCentavos': targetAmountCentavos,
        'currentBalanceCentavos': 0,
        'deadline': deadline != null ? Timestamp.fromDate(deadline) : null,
        'isCompleted': false,
        'createdAt': Timestamp.fromDate(now),
        'updatedAt': null,
      });
      return docRef.id;
    } on FirebaseException catch (e) {
      throw SavingsServiceException(_mapFirestoreError(e));
    }
  }

  /// Updates an existing savings goal and recalculates isCompleted.
  Future<void> updateSavingsGoal({
    required String goalId,
    required String goalName,
    required int targetAmountCentavos,
    DateTime? deadline,
  }) async {
    final trimmedName = goalName.trim();
    if (trimmedName.isEmpty) {
      throw const SavingsServiceException('Please enter a savings goal name.');
    }
    if (targetAmountCentavos <= 0) {
      throw const SavingsServiceException(
        'Target amount must be greater than zero.',
      );
    }

    try {
      await _db.runTransaction<void>((transaction) async {
        final goalDocRef = _goalsRef.doc(goalId);
        final snapshot = await transaction.get(goalDocRef);

        if (!snapshot.exists) {
          throw const SavingsServiceException('Savings goal was not found.');
        }

        final data =
            (snapshot.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
        final currentBalance =
            (data['currentBalanceCentavos'] as num?)?.toInt() ?? 0;
        final isCompleted = currentBalance >= targetAmountCentavos;

        transaction.update(goalDocRef, <String, dynamic>{
          'goalName': trimmedName,
          'targetAmountCentavos': targetAmountCentavos,
          'deadline': deadline != null ? Timestamp.fromDate(deadline) : null,
          'isCompleted': isCompleted,
          'updatedAt': Timestamp.fromDate(DateTime.now()),
        });
      });
    } on SavingsServiceException {
      rethrow;
    } on FirebaseException catch (e) {
      throw SavingsServiceException(_mapFirestoreError(e));
    }
  }

  /// Atomically records a contribution and updates the goal's balance & completion flag.
  /// Returns true if this contribution completed (or kept completed) the goal.
  Future<bool> addContribution({
    required String goalId,
    required int amountCentavos,
    DateTime? contributedAt,
  }) async {
    if (amountCentavos <= 0) {
      throw const SavingsServiceException(
        'Contribution amount must be greater than zero.',
      );
    }

    try {
      return await _db.runTransaction<bool>((transaction) async {
        final goalDocRef = _goalsRef.doc(goalId);
        final goalSnapshot = await transaction.get(goalDocRef);

        if (!goalSnapshot.exists) {
          throw const SavingsServiceException('Savings goal was not found.');
        }

        final data =
            (goalSnapshot.data() as Map<String, dynamic>?) ??
            <String, dynamic>{};
        final currentBalance =
            (data['currentBalanceCentavos'] as num?)?.toInt() ?? 0;
        final targetAmount =
            (data['targetAmountCentavos'] as num?)?.toInt() ?? 0;

        final remainingAmount = targetAmount - currentBalance;
        if (remainingAmount <= 0) {
          throw const SavingsServiceException(
            'This savings goal is already completed.',
          );
        }
        if (amountCentavos > remainingAmount) {
          throw const SavingsServiceException(
            'Contribution amount cannot exceed the remaining target.',
          );
        }

        final updatedBalance = currentBalance + amountCentavos;
        final isCompleted = updatedBalance >= targetAmount;
        final now = DateTime.now();

        final contributionDocRef = _contributionsRef(goalId).doc();
        transaction.set(contributionDocRef, <String, dynamic>{
          'amountCentavos': amountCentavos,
          'contributedAt': Timestamp.fromDate(contributedAt ?? now),
          'createdAt': Timestamp.fromDate(now),
        });

        transaction.update(goalDocRef, <String, dynamic>{
          'currentBalanceCentavos': updatedBalance,
          'isCompleted': isCompleted,
          'updatedAt': Timestamp.fromDate(now),
        });

        return isCompleted;
      });
    } on SavingsServiceException {
      rethrow;
    } on FirebaseException catch (e) {
      throw SavingsServiceException(_mapFirestoreError(e));
    }
  }

  /// Streams contribution history for a specific savings goal.
  Stream<List<SavingsContribution>> watchContributions(String goalId) {
    return _contributionsRef(goalId)
        .orderBy('contributedAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map(SavingsContribution.fromFirestore).toList(),
        );
  }

  /// Deletes a savings goal and any contribution documents in its subcollection
  /// safely within Firestore's 500-write batch limit.
  Future<void> deleteSavingsGoal(String goalId) async {
    try {
      final contributionsSnapshot = await _contributionsRef(goalId).get();
      final refsToDelete = <DocumentReference>[
        for (final doc in contributionsSnapshot.docs) doc.reference,
        _goalsRef.doc(goalId),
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
      throw SavingsServiceException(_mapFirestoreError(e));
    }
  }

  String _mapFirestoreError(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'You do not have permission to access these savings records.';
      case 'unavailable':
        return 'Network unavailable. Please check your connection and try again.';
      case 'not-found':
        return 'The requested savings record could not be found.';
      default:
        return 'Unable to process your savings request. Please try again.';
    }
  }
}
