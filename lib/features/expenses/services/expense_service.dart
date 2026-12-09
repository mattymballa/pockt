import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ExpenseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _expenses {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    return _firestore.collection('users').doc(user.uid).collection('expenses');
  }

  Future<String> addExpense({
    required int amountCentavos,
    required String description,
    String? category,
    required DateTime expenseAt,
    String? expenseId,
  }) async {
    final expenseData = {
      'amountCentavos': amountCentavos,
      'description': description,
      'category': category,
      'expenseAt': Timestamp.fromDate(expenseAt),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (expenseId != null) {
      await _expenses.doc(expenseId).set(expenseData);
      return expenseId;
    }

    final doc = await _expenses.add(expenseData);
    return doc.id;
  }

  /// Creates an expense only if its deterministic ID does not exist.
  /// Safe to call repeatedly without creating duplicate expenses.
  Future<String> addExpenseIfMissing({
    required int amountCentavos,
    required String description,
    String? category,
    required DateTime expenseAt,
    required String expenseId,
  }) async {
    final expenseRef = _expenses.doc(expenseId);

    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(expenseRef);

      if (existing.exists) return;

      transaction.set(expenseRef, {
        'amountCentavos': amountCentavos,
        'description': description,
        'category': category,
        'expenseAt': Timestamp.fromDate(expenseAt),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    return expenseId;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getExpenses() {
    return _expenses.orderBy('expenseAt', descending: true).snapshots();
  }

  Future<void> updateExpense({
    required String expenseId,
    required int amountCentavos,
    required String description,
    String? category,
    required DateTime expenseAt,
  }) async {
    await _expenses.doc(expenseId).update({
      'amountCentavos': amountCentavos,
      'description': description,
      'category': category,
      'expenseAt': Timestamp.fromDate(expenseAt),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteExpense(String expenseId) async {
    await _expenses.doc(expenseId).delete();
  }
}
