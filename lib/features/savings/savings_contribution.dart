import 'package:cloud_firestore/cloud_firestore.dart';

class SavingsContribution {
  final String id;
  final int amountCentavos;
  final DateTime contributedAt;
  final DateTime createdAt;

  const SavingsContribution({
    required this.id,
    required this.amountCentavos,
    required this.contributedAt,
    required this.createdAt,
  });

  factory SavingsContribution.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return SavingsContribution(
      id: doc.id,
      amountCentavos: (data['amountCentavos'] as num?)?.toInt() ?? 0,
      contributedAt:
          (data['contributedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'amountCentavos': amountCentavos,
      'contributedAt': Timestamp.fromDate(contributedAt),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
