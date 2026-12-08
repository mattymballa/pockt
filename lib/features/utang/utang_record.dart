import 'package:cloud_firestore/cloud_firestore.dart';

class UtangRecord {
  final String id;
  final String personName;
  final String transactionType;
  final String? description;
  final int totalAmountCentavos;
  final int outstandingBalanceCentavos;
  final DateTime? dueDate;
  final String status;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const UtangRecord({
    required this.id,
    required this.personName,
    required this.transactionType,
    this.description,
    required this.totalAmountCentavos,
    required this.outstandingBalanceCentavos,
    this.dueDate,
    required this.status,
    required this.createdAt,
    this.updatedAt,
  });

  bool get isBorrowed => transactionType == 'Borrowed';
  bool get isLent => transactionType == 'Lent';
  bool get isSettled => status == 'Paid' || outstandingBalanceCentavos == 0;

  int get paidAmountCentavos {
    final paid = totalAmountCentavos - outstandingBalanceCentavos;
    return paid > 0 ? paid : 0;
  }

  double get progressRatio {
    if (totalAmountCentavos <= 0) return 0.0;
    final ratio = paidAmountCentavos / totalAmountCentavos;
    return ratio.clamp(0.0, 1.0);
  }

  factory UtangRecord.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    final total = (data['totalAmountCentavos'] as num?)?.toInt() ?? 0;
    final outstanding =
        (data['outstandingBalanceCentavos'] as num?)?.toInt() ?? total;
    final rawDesc = (data['description'] as String?)?.trim();

    return UtangRecord(
      id: doc.id,
      personName: (data['personName'] as String? ?? '').trim(),
      transactionType: (data['transactionType'] as String? ?? 'Borrowed')
          .trim(),
      description: (rawDesc == null || rawDesc.isEmpty) ? null : rawDesc,
      totalAmountCentavos: total,
      outstandingBalanceCentavos: outstanding,
      dueDate: (data['dueDate'] as Timestamp?)?.toDate(),
      status: (data['status'] as String? ?? 'Pending').trim(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'personName': personName.trim(),
      'transactionType': transactionType.trim(),
      'description': description?.trim(),
      'totalAmountCentavos': totalAmountCentavos,
      'outstandingBalanceCentavos': outstandingBalanceCentavos,
      'dueDate': dueDate != null ? Timestamp.fromDate(dueDate!) : null,
      'status': status.trim(),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }
}
