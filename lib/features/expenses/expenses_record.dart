
import 'package:cloud_firestore/cloud_firestore.dart';

class ExpenseRecord {
  final String id;
  final int amountCentavos;
  final String description;
  final String? category;
  final DateTime expenseAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  ExpenseRecord({
    required this.id,
    required this.amountCentavos,
    required this.description,
    this.category,
    required this.expenseAt,
    this.createdAt,
    this.updatedAt,
  });

  factory ExpenseRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data()!;

    return ExpenseRecord(
      id: snapshot.id,
      amountCentavos: data['amountCentavos'] as int,
      description: data['description'] as String,
      category: data['category'] as String?,
      expenseAt: (data['expenseAt'] as Timestamp).toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'amountCentavos': amountCentavos,
      'description': description,
      'category': category,
      'expenseAt': Timestamp.fromDate(expenseAt),
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
      'updatedAt': updatedAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt!),
    };
  }
}
