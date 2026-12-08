import 'package:cloud_firestore/cloud_firestore.dart';

class UtangPayment {
  final String id;
  final int amountCentavos;
  final DateTime paidAt;
  final DateTime createdAt;

  const UtangPayment({
    required this.id,
    required this.amountCentavos,
    required this.paidAt,
    required this.createdAt,
  });

  factory UtangPayment.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return UtangPayment(
      id: doc.id,
      amountCentavos: (data['amountCentavos'] as num?)?.toInt() ?? 0,
      paidAt: (data['paidAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'amountCentavos': amountCentavos,
      'paidAt': Timestamp.fromDate(paidAt),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
