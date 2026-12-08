import 'package:cloud_firestore/cloud_firestore.dart';

class SavingsGoal {
  final String id;
  final String goalName;
  final int targetAmountCentavos;
  final int currentBalanceCentavos;
  final DateTime? deadline;
  final bool isCompleted;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const SavingsGoal({
    required this.id,
    required this.goalName,
    required this.targetAmountCentavos,
    required this.currentBalanceCentavos,
    this.deadline,
    required this.isCompleted,
    required this.createdAt,
    this.updatedAt,
  });

  int get remainingAmountCentavos {
    final remaining = targetAmountCentavos - currentBalanceCentavos;
    return remaining > 0 ? remaining : 0;
  }

  double get progressRatio {
    if (targetAmountCentavos <= 0) return 0.0;
    final ratio = currentBalanceCentavos / targetAmountCentavos;
    return ratio.clamp(0.0, 1.0);
  }

  factory SavingsGoal.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return SavingsGoal(
      id: doc.id,
      goalName: (data['goalName'] as String? ?? '').trim(),
      targetAmountCentavos:
          (data['targetAmountCentavos'] as num?)?.toInt() ?? 0,
      currentBalanceCentavos:
          (data['currentBalanceCentavos'] as num?)?.toInt() ?? 0,
      deadline: (data['deadline'] as Timestamp?)?.toDate(),
      isCompleted: data['isCompleted'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'goalName': goalName.trim(),
      'targetAmountCentavos': targetAmountCentavos,
      'currentBalanceCentavos': currentBalanceCentavos,
      'deadline': deadline != null ? Timestamp.fromDate(deadline!) : null,
      'isCompleted': isCompleted,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }
}
