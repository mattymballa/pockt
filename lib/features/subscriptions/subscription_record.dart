import 'package:cloud_firestore/cloud_firestore.dart';

class SubscriptionRecord {
  final String id;
  final String serviceName;
  final int amountCentavos;
  final String billingCycle;
  final DateTime nextBillingDate;
  final bool isActive;
  final bool isPaid;
  final DateTime? lastPaidAt;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const SubscriptionRecord({
    required this.id,
    required this.serviceName,
    required this.amountCentavos,
    required this.billingCycle,
    required this.nextBillingDate,
    required this.isActive,
    required this.isPaid,
    this.lastPaidAt,
    required this.createdAt,
    this.updatedAt,
  });

  factory SubscriptionRecord.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return SubscriptionRecord(
      id: doc.id,
      serviceName: (data['serviceName'] as String? ?? '').trim(),
      amountCentavos: (data['amountCentavos'] as num?)?.toInt() ?? 0,
      billingCycle: (data['billingCycle'] as String? ?? 'Monthly').trim(),
      nextBillingDate:
          (data['nextBillingDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isActive: data['isActive'] as bool? ?? true,
      isPaid: data['isPaid'] as bool? ?? false,
      lastPaidAt: (data['lastPaidAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'serviceName': serviceName.trim(),
      'amountCentavos': amountCentavos,
      'billingCycle': billingCycle.trim(),
      'nextBillingDate': Timestamp.fromDate(nextBillingDate),
      'isActive': isActive,
      'isPaid': isPaid,
      'lastPaidAt': lastPaidAt != null ? Timestamp.fromDate(lastPaidAt!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }
}
