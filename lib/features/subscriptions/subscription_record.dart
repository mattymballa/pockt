import 'package:cloud_firestore/cloud_firestore.dart';

class SubscriptionRecord {
  static const List<String> allowedBillingCycles = <String>[
    'Weekly',
    'Monthly',
    'Annually',
  ];

  final String id;
  final String subscriptionName;
  final int paymentAmountCentavos;
  final String billingCycle;
  final DateTime nextDueDate;
  final bool isActive;
  final bool isPaid;
  final DateTime? lastPaidAt;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const SubscriptionRecord({
    required this.id,
    required this.subscriptionName,
    required this.paymentAmountCentavos,
    required this.billingCycle,
    required this.nextDueDate,
    required this.isActive,
    required this.isPaid,
    this.lastPaidAt,
    required this.createdAt,
    this.updatedAt,
  });

  static String? normalizeBillingCycle(String? raw) {
    if (raw == null) return null;
    switch (raw.trim().toLowerCase()) {
      case 'weekly':
        return 'Weekly';
      case 'monthly':
        return 'Monthly';
      case 'annually':
        return 'Annually';
      default:
        return null;
    }
  }

  /// True when marked paid for the current billing cycle and the rolled due date
  /// is still in the future.
  bool get isSettledForCurrentCycle {
    if (!isPaid) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(
      nextDueDate.year,
      nextDueDate.month,
      nextDueDate.day,
    );
    return dueDay.isAfter(today);
  }

  factory SubscriptionRecord.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    final rawName =
        (data['subscriptionName'] ?? data['serviceName']) as String? ?? '';
    final rawAmount =
        (data['paymentAmountCentavos'] ?? data['amountCentavos']) as num?;
    final rawDue =
        (data['nextDueDate'] ?? data['nextBillingDate']) as Timestamp?;
    final rawCycle = (data['billingCycle'] as String? ?? '').trim();
    final normalizedCycle = normalizeBillingCycle(rawCycle) ?? rawCycle;

    return SubscriptionRecord(
      id: doc.id,
      subscriptionName: rawName.trim(),
      paymentAmountCentavos: rawAmount?.toInt() ?? 0,
      billingCycle: normalizedCycle,
      nextDueDate: rawDue?.toDate() ?? DateTime.now(),
      isActive: data['isActive'] as bool? ?? true,
      isPaid: data['isPaid'] as bool? ?? false,
      lastPaidAt: (data['lastPaidAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'subscriptionName': subscriptionName.trim(),
      'paymentAmountCentavos': paymentAmountCentavos,
      'billingCycle': billingCycle.trim(),
      'nextDueDate': Timestamp.fromDate(nextDueDate),
      'isActive': isActive,
      'isPaid': isPaid,
      'lastPaidAt': lastPaidAt != null ? Timestamp.fromDate(lastPaidAt!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }
}
