
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ExpenseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get the currently authenticated user's expense collection.
  CollectionReference<Map<String, dynamic>> get _expenses {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('expenses');
  }

  // Add a new expense with optional custom expense ID.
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
    } else {
      final doc = await _expenses.add(expenseData);
      return doc.id;
    }
  }

  // Retrieve expenses as a real-time stream.
  Stream<QuerySnapshot<Map<String, dynamic>>> getExpenses() {
    return _expenses
        .orderBy('expenseAt', descending: true)
        .snapshots();
  }

  // Update an existing expense.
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

  // Delete an expense.
  Future<void> deleteExpense(String expenseId) async {
    await _expenses.doc(expenseId).delete();
  }
}
