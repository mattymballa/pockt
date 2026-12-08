import 'package:cloud_firestore/cloud_firestore.dart';

class SubscriptionPayment {
  final String id;
  final int amountCentavos;
  final DateTime paidAt;
  final DateTime createdAt;

  const SubscriptionPayment({
    required this.id,
    required this.amountCentavos,
    required this.paidAt,
    required this.createdAt,
  });

  factory SubscriptionPayment.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return SubscriptionPayment(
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
