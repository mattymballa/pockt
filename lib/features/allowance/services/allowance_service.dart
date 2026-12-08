
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../allowance_record.dart';

class AllowanceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _allowances {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('allowances');
  }

  // Add a new allowance.
  Future<String> addAllowance({
    required int totalAllowanceCentavos,
    required String period,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final doc = await _allowances.add({
      'totalAllowanceCentavos': totalAllowanceCentavos,
      'period': period,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return doc.id;
  }

  // Get the user's allowances in real time.
  Stream<List<AllowanceRecord>> getAllowances() {
    return _allowances.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => AllowanceRecord.fromFirestore(doc))
          .toList();
    });
  }

  // Update an existing allowance.
  Future<void> updateAllowance({
    required String allowanceId,
    required int totalAllowanceCentavos,
    required String period,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    await _allowances.doc(allowanceId).update({
      'totalAllowanceCentavos': totalAllowanceCentavos,
      'period': period,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Delete an allowance.
  Future<void> deleteAllowance(String allowanceId) async {
    await _allowances.doc(allowanceId).delete();
  }
}
