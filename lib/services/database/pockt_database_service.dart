import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore data layer for POCKT.
///
/// Authentication is intentionally handled outside this class.
/// Pass the Firebase Authentication UID to every method as [uid].
/// Firestore rules must enforce request.auth.uid == uid.
///
/// Money is stored as integer centavos to avoid floating-point rounding.
/// Convert pesos to centavos with pesosToCentavos() and back with
/// centavosToPesos().
class PocktDatabaseService {
  PocktDatabaseService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const String users = 'users';

  CollectionReference<Map<String, dynamic>> _userCollection(
    String uid,
    String collection,
  ) {
    _requireUid(uid);
    return _db.collection(users).doc(uid).collection(collection);
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) {
    _requireUid(uid);
    return _db.collection(users).doc(uid);
  }

  static void _requireUid(String uid) {
    if (uid.trim().isEmpty) {
      throw ArgumentError.value(
        uid,
        'uid',
        'A signed-in user UID is required.',
      );
    }
  }

  static void _requirePositiveMoney(int centavos, String field) {
    if (centavos <= 0) {
      throw ArgumentError.value(
        centavos,
        field,
        'Amount must be greater than zero.',
      );
    }
  }

  static int pesosToCentavos(num pesos) => (pesos * 100).round();

  static double centavosToPesos(num centavos) => centavos / 100;

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static DateTime _timestampDate(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    throw StateError('Missing or invalid date field: $key');
  }

  static Map<String, dynamic> _withDates(Map<String, dynamic> data) {
    return data.map((key, value) {
      if (value is Timestamp) return MapEntry(key, value.toDate());
      return MapEntry(key, value);
    });
  }

  // ---------------------------------------------------------------------------
  // USER PROFILE
  // A profile document is keyed by the Firebase Auth UID. Do not store passwords
  // or password hashes in Firestore.
  // ---------------------------------------------------------------------------

  Future<void> createOrUpdateUserProfile({
    required String uid,
    required String name,
    required String email,
  }) async {
    _requireUid(uid);

    if (name.trim().isEmpty || email.trim().isEmpty) {
      throw ArgumentError('Name and email are required.');
    }

    final profileRef = _userDoc(uid);
    final snapshot = await profileRef.get();

    final data = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (!snapshot.exists) {
      data['createdAt'] = FieldValue.serverTimestamp();
    }

    await profileRef.set(data, SetOptions(merge: true));
  }

  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final snapshot = await _userDoc(uid).get();
    return snapshot.exists ? _withDates(snapshot.data()!) : null;
  }

  // ---------------------------------------------------------------------------
  // ALLOWANCES
  // ---------------------------------------------------------------------------

  Future<String> addAllowance({
    required String uid,
    required int totalAllowanceCentavos,
    required String period,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    _requirePositiveMoney(totalAllowanceCentavos, 'totalAllowanceCentavos');
    const periods = {'Daily', 'Weekly', 'Biweekly', 'Monthly'};
    if (!periods.contains(period))
      throw ArgumentError('Invalid allowance period.');
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate);
    if (end.isBefore(start))
      throw ArgumentError('End date must not be before start date.');
    if (totalAllowanceCentavos > 99999900) {
      throw ArgumentError('Allowance cannot exceed PHP 999,999.00.');
    }

    final doc = _userCollection(uid, 'allowances').doc();
    await doc.set({
      'totalAllowanceCentavos': totalAllowanceCentavos,
      'period': period,
      'startDate': Timestamp.fromDate(start),
      'endDate': Timestamp.fromDate(end),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Stream<List<Map<String, dynamic>>> watchAllowances(String uid) {
    return _userCollection(uid, 'allowances')
        .orderBy('startDate', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => {'id': d.id, ..._withDates(d.data())}).toList(),
        );
  }

  Future<void> updateAllowance({
    required String uid,
    required String allowanceId,
    int? totalAllowanceCentavos,
    String? period,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final ref = _userCollection(uid, 'allowances').doc(allowanceId);
    final currentSnapshot = await ref.get();
    if (!currentSnapshot.exists) throw StateError('Allowance not found.');
    final currentData = currentSnapshot.data()!;
    final finalStart = _dateOnly(
      startDate ?? _timestampDate(currentData, 'startDate'),
    );
    final finalEnd = _dateOnly(
      endDate ?? _timestampDate(currentData, 'endDate'),
    );
    if (finalEnd.isBefore(finalStart)) {
      throw ArgumentError('End date must not be before start date.');
    }

    final patch = <String, dynamic>{'updatedAt': FieldValue.serverTimestamp()};
    if (totalAllowanceCentavos != null) {
      _requirePositiveMoney(totalAllowanceCentavos, 'totalAllowanceCentavos');
      if (totalAllowanceCentavos > 99999900)
        throw ArgumentError('Allowance exceeds PHP 999,999.00.');
      patch['totalAllowanceCentavos'] = totalAllowanceCentavos;
    }
    if (period != null) {
      if (!{'Daily', 'Weekly', 'Biweekly', 'Monthly'}.contains(period)) {
        throw ArgumentError('Invalid allowance period.');
      }
      patch['period'] = period;
    }
    if (startDate != null)
      patch['startDate'] = Timestamp.fromDate(_dateOnly(startDate));
    if (endDate != null)
      patch['endDate'] = Timestamp.fromDate(_dateOnly(endDate));
    await ref.update(patch);
  }

  Future<void> deleteAllowance(String uid, String allowanceId) async {
    await _userCollection(uid, 'allowances').doc(allowanceId).delete();
  }

  // ---------------------------------------------------------------------------
  // EXPENSES
  // ---------------------------------------------------------------------------

  Future<String> addExpense({
    required String uid,
    required int amountCentavos,
    required String description,
    String? category,
    DateTime? expenseDate,
  }) async {
    _requirePositiveMoney(amountCentavos, 'amountCentavos');
    if (description.trim().isEmpty)
      throw ArgumentError('Description is required.');
    final doc = _userCollection(uid, 'expenses').doc();
    await doc.set({
      'amountCentavos': amountCentavos,
      'description': description.trim(),
      'category': category?.trim(),
      'expenseAt': Timestamp.fromDate(expenseDate ?? DateTime.now()),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Stream<List<Map<String, dynamic>>> watchExpenses(String uid) {
    return _userCollection(uid, 'expenses')
        .orderBy('expenseAt', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => {'id': d.id, ..._withDates(d.data())}).toList(),
        );
  }

  Future<void> updateExpense({
    required String uid,
    required String expenseId,
    int? amountCentavos,
    String? description,
    String? category,
    DateTime? expenseDate,
  }) async {
    final patch = <String, dynamic>{'updatedAt': FieldValue.serverTimestamp()};
    if (amountCentavos != null) {
      _requirePositiveMoney(amountCentavos, 'amountCentavos');
      patch['amountCentavos'] = amountCentavos;
    }
    if (description != null) {
      if (description.trim().isEmpty)
        throw ArgumentError('Description is required.');
      patch['description'] = description.trim();
    }
    if (category != null) patch['category'] = category.trim();
    if (expenseDate != null)
      patch['expenseAt'] = Timestamp.fromDate(expenseDate);
    await _userCollection(uid, 'expenses').doc(expenseId).update(patch);
  }

  Future<void> deleteExpense(String uid, String expenseId) async {
    await _userCollection(uid, 'expenses').doc(expenseId).delete();
  }

  // ---------------------------------------------------------------------------
  // SAVINGS GOALS + CONTRIBUTIONS
  // ---------------------------------------------------------------------------

  Future<String> addSavingsGoal({
    required String uid,
    required String goalName,
    required int targetAmountCentavos,
    DateTime? deadline,
  }) async {
    _requirePositiveMoney(targetAmountCentavos, 'targetAmountCentavos');
    if (goalName.trim().isEmpty) throw ArgumentError('Goal name is required.');

    // Firestore has no native UNIQUE(user_id, goal_name) constraint.
    // This query provides a friendly duplicate check; rules still enforce ownership.
    final duplicate = await _userCollection(
      uid,
      'savingsGoals',
    ).where('goalName', isEqualTo: goalName.trim()).limit(1).get();
    if (duplicate.docs.isNotEmpty)
      throw StateError('A savings goal with this name already exists.');

    final doc = _userCollection(uid, 'savingsGoals').doc();
    await doc.set({
      'goalName': goalName.trim(),
      'targetAmountCentavos': targetAmountCentavos,
      'currentBalanceCentavos': 0,
      'deadline': deadline == null
          ? null
          : Timestamp.fromDate(_dateOnly(deadline)),
      'isCompleted': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Stream<List<Map<String, dynamic>>> watchSavingsGoals(String uid) {
    return _userCollection(uid, 'savingsGoals')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => {'id': d.id, ..._withDates(d.data())}).toList(),
        );
  }

  Future<void> contributeToSavings({
    required String uid,
    required String goalId,
    required int amountCentavos,
    DateTime? contributedAt,
  }) async {
    _requirePositiveMoney(amountCentavos, 'amountCentavos');
    final goalRef = _userCollection(uid, 'savingsGoals').doc(goalId);
    final contributionRef = goalRef.collection('contributions').doc();

    await _db.runTransaction((transaction) async {
      final goal = await transaction.get(goalRef);
      if (!goal.exists) throw StateError('Savings goal not found.');
      final data = goal.data()!;
      final current = (data['currentBalanceCentavos'] as num?)?.toInt() ?? 0;
      final target = (data['targetAmountCentavos'] as num).toInt();
      final next = current + amountCentavos;
      transaction.set(contributionRef, {
        'amountCentavos': amountCentavos,
        'contributedAt': Timestamp.fromDate(contributedAt ?? DateTime.now()),
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(goalRef, {
        'currentBalanceCentavos': next,
        'isCompleted': next >= target,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<Map<String, dynamic>>> watchSavingsContributions(
    String uid,
    String goalId,
  ) {
    return _userCollection(uid, 'savingsGoals')
        .doc(goalId)
        .collection('contributions')
        .orderBy('contributedAt', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => {'id': d.id, ..._withDates(d.data())}).toList(),
        );
  }

  Future<void> deleteSavingsGoal(String uid, String goalId) async {
    final goalRef = _userCollection(uid, 'savingsGoals').doc(goalId);
    final contributions = await goalRef.collection('contributions').get();
    final batch = _db.batch();
    for (final doc in contributions.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(goalRef);
    await batch.commit();
  }

  // ---------------------------------------------------------------------------
  // UTANG + PAYMENTS
  // ---------------------------------------------------------------------------

  Future<String> addUtang({
    required String uid,
    required String personName,
    required String transactionType,
    required int totalAmountCentavos,
    String? description,
    DateTime? dueDate,
  }) async {
    _requirePositiveMoney(totalAmountCentavos, 'totalAmountCentavos');
    if (personName.trim().isEmpty)
      throw ArgumentError('Person name is required.');
    if (!{'Borrowed', 'Lent'}.contains(transactionType)) {
      throw ArgumentError('transactionType must be Borrowed or Lent.');
    }
    final doc = _userCollection(uid, 'utang').doc();
    await doc.set({
      'personName': personName.trim(),
      'transactionType': transactionType,
      'description': description?.trim(),
      'totalAmountCentavos': totalAmountCentavos,
      'outstandingBalanceCentavos': totalAmountCentavos,
      'dueDate': dueDate == null
          ? null
          : Timestamp.fromDate(_dateOnly(dueDate)),
      'status': 'Pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Stream<List<Map<String, dynamic>>> watchUtang(String uid) {
    return _userCollection(uid, 'utang')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => {'id': d.id, ..._withDates(d.data())}).toList(),
        );
  }

  Future<void> recordUtangPayment({
    required String uid,
    required String utangId,
    required int amountCentavos,
    DateTime? paidAt,
  }) async {
    _requirePositiveMoney(amountCentavos, 'amountCentavos');
    final utangRef = _userCollection(uid, 'utang').doc(utangId);
    final paymentRef = utangRef.collection('payments').doc();

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(utangRef);
      if (!snapshot.exists) throw StateError('Utang record not found.');
      final data = snapshot.data()!;
      final outstanding = (data['outstandingBalanceCentavos'] as num).toInt();
      final total = (data['totalAmountCentavos'] as num).toInt();
      if (amountCentavos > outstanding)
        throw ArgumentError('Payment exceeds outstanding balance.');
      final remaining = outstanding - amountCentavos;
      final status = remaining == 0
          ? 'Paid'
          : (remaining < total ? 'Partially Paid' : 'Pending');

      transaction.set(paymentRef, {
        'amountCentavos': amountCentavos,
        'paidAt': Timestamp.fromDate(paidAt ?? DateTime.now()),
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(utangRef, {
        'outstandingBalanceCentavos': remaining,
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<Map<String, dynamic>>> watchUtangPayments(
    String uid,
    String utangId,
  ) {
    return _userCollection(uid, 'utang')
        .doc(utangId)
        .collection('payments')
        .orderBy('paidAt', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => {'id': d.id, ..._withDates(d.data())}).toList(),
        );
  }

  // ---------------------------------------------------------------------------
  // SUBSCRIPTIONS + PAYMENTS
  // ---------------------------------------------------------------------------

  Future<String> addSubscription({
    required String uid,
    required String subscriptionName,
    required int paymentAmountCentavos,
    required String billingCycle,
    required DateTime nextDueDate,
  }) async {
    _requirePositiveMoney(paymentAmountCentavos, 'paymentAmountCentavos');
    if (subscriptionName.trim().isEmpty)
      throw ArgumentError('Subscription name is required.');
    if (!{'Weekly', 'Monthly', 'Annually'}.contains(billingCycle)) {
      throw ArgumentError('Invalid billing cycle.');
    }
    final duplicate = await _userCollection(uid, 'subscriptions')
        .where('subscriptionName', isEqualTo: subscriptionName.trim())
        .limit(1)
        .get();
    if (duplicate.docs.isNotEmpty)
      throw StateError('This subscription already exists.');

    final doc = _userCollection(uid, 'subscriptions').doc();
    await doc.set({
      'subscriptionName': subscriptionName.trim(),
      'paymentAmountCentavos': paymentAmountCentavos,
      'billingCycle': billingCycle,
      'nextDueDate': Timestamp.fromDate(_dateOnly(nextDueDate)),
      'isPaid': false,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Stream<List<Map<String, dynamic>>> watchSubscriptions(String uid) {
    return _userCollection(uid, 'subscriptions')
        .orderBy('nextDueDate')
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => {'id': d.id, ..._withDates(d.data())}).toList(),
        );
  }

  Future<void> recordSubscriptionPayment({
    required String uid,
    required String subscriptionId,
    required int amountCentavos,
    required DateTime nextDueDate,
    DateTime? paidAt,
  }) async {
    _requirePositiveMoney(amountCentavos, 'amountCentavos');
    final subRef = _userCollection(uid, 'subscriptions').doc(subscriptionId);
    final paymentRef = subRef.collection('payments').doc();

    await _db.runTransaction((transaction) async {
      final sub = await transaction.get(subRef);
      if (!sub.exists) throw StateError('Subscription not found.');
      transaction.set(paymentRef, {
        'amountCentavos': amountCentavos,
        'paidAt': Timestamp.fromDate(paidAt ?? DateTime.now()),
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(subRef, {
        'isPaid': true,
        'nextDueDate': Timestamp.fromDate(_dateOnly(nextDueDate)),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> setSubscriptionActive({
    required String uid,
    required String subscriptionId,
    required bool isActive,
  }) async {
    await _userCollection(uid, 'subscriptions').doc(subscriptionId).update({
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // NOTIFICATIONS
  // ---------------------------------------------------------------------------

  Future<String> addNotification({
    required String uid,
    required String type,
    required String message,
    DateTime? remindAt,
  }) async {
    const types = {
      'SPENDING_WARNING',
      'SAVINGS_COMPLETED',
      'UTANG_REMINDER',
      'UTANG_SETTLED',
      'SUBSCRIPTION_REMINDER',
    };
    if (!types.contains(type))
      throw ArgumentError('Invalid notification type.');
    if (message.trim().isEmpty) throw ArgumentError('Message is required.');
    final doc = _userCollection(uid, 'notifications').doc();
    await doc.set({
      'type': type,
      'message': message.trim(),
      'remindAt': remindAt == null ? null : Timestamp.fromDate(remindAt),
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Stream<List<Map<String, dynamic>>> watchNotifications(
    String uid, {
    bool unreadOnly = false,
  }) {
    Query<Map<String, dynamic>> query = _userCollection(uid, 'notifications');
    if (unreadOnly) query = query.where('isRead', isEqualTo: false);
    return query
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => {'id': d.id, ..._withDates(d.data())}).toList(),
        );
  }

  Future<void> markNotificationRead({
    required String uid,
    required String notificationId,
    bool isRead = true,
  }) async {
    await _userCollection(
      uid,
      'notifications',
    ).doc(notificationId).update({'isRead': isRead});
  }

  // ---------------------------------------------------------------------------
  // SQL VIEW REPLACEMENTS
  // ---------------------------------------------------------------------------

  /// Replaces daily_limit_summary.
  /// Uses the active allowance that contains today's date.
  /// Remaining = allowance - expenses - savings contributions in the period.
  Future<Map<String, dynamic>?> getDailyLimitSummary(
    String uid, {
    DateTime? today,
  }) async {
    final now = _dateOnly(today ?? DateTime.now());
    final allowanceSnapshot = await _userCollection(uid, 'allowances')
        .where('startDate', isLessThanOrEqualTo: Timestamp.fromDate(now))
        .orderBy('startDate', descending: true)
        .get();

    QueryDocumentSnapshot<Map<String, dynamic>>? active;
    for (final doc in allowanceSnapshot.docs) {
      final end = _timestampDate(doc.data(), 'endDate');
      if (!end.isBefore(now)) {
        active = doc;
        break;
      }
    }
    if (active == null) return null;

    final allowance = active.data();
    final start = _timestampDate(allowance, 'startDate');
    final end = _timestampDate(allowance, 'endDate');
    final endExclusive = end.add(const Duration(days: 1));

    final expenses = await _userCollection(uid, 'expenses')
        .where('expenseAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('expenseAt', isLessThan: Timestamp.fromDate(endExclusive))
        .get();

    final goals = await _userCollection(uid, 'savingsGoals').get();
    int savingsCentavos = 0;
    for (final goal in goals.docs) {
      final contributions = await goal.reference
          .collection('contributions')
          .where(
            'contributedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(start),
          )
          .where('contributedAt', isLessThan: Timestamp.fromDate(endExclusive))
          .get();
      for (final contribution in contributions.docs) {
        savingsCentavos += (contribution.data()['amountCentavos'] as num)
            .toInt();
      }
    }

    final expenseCentavos = expenses.docs.fold<int>(
      0,
      (total, doc) => total + (doc.data()['amountCentavos'] as num).toInt(),
    );
    final totalAllowance = (allowance['totalAllowanceCentavos'] as num).toInt();
    final remaining = totalAllowance - expenseCentavos - savingsCentavos;
    final daysRemaining = end.difference(now).inDays + 1;
    return {
      'allowanceId': active.id,
      'totalAllowanceCentavos': totalAllowance,
      'totalExpensesCentavos': expenseCentavos,
      'totalSavingsContributionsCentavos': savingsCentavos,
      'remainingAllowanceCentavos': remaining,
      'daysRemaining': daysRemaining < 1 ? 1 : daysRemaining,
      'dailyLimitCentavos':
          (remaining / (daysRemaining < 1 ? 1 : daysRemaining)).round(),
    };
  }

  /// Replaces dashboard_summary.
  Future<Map<String, int>> getDashboardSummary(
    String uid, {
    DateTime? today,
  }) async {
    final now = _dateOnly(today ?? DateTime.now());
    final goals = await _userCollection(uid, 'savingsGoals').get();
    final utang = await _userCollection(uid, 'utang').get();
    final subscriptions = await _userCollection(uid, 'subscriptions')
        .where('isActive', isEqualTo: true)
        .where('isPaid', isEqualTo: false)
        .where(
          'nextDueDate',
          isLessThanOrEqualTo: Timestamp.fromDate(
            now.add(const Duration(days: 7)),
          ),
        )
        .get();

    var totalSaved = 0;
    for (final doc in goals.docs) {
      totalSaved +=
          (doc.data()['currentBalanceCentavos'] as num?)?.toInt() ?? 0;
    }

    var totalIOwe = 0;
    var totalOwedToMe = 0;
    for (final doc in utang.docs) {
      final data = doc.data();
      final balance = (data['outstandingBalanceCentavos'] as num).toInt();
      if (data['status'] == 'Paid') continue;
      if (data['transactionType'] == 'Borrowed') totalIOwe += balance;
      if (data['transactionType'] == 'Lent') totalOwedToMe += balance;
    }

    var subscriptionsDue = 0;
    for (final doc in subscriptions.docs) {
      subscriptionsDue += (doc.data()['paymentAmountCentavos'] as num).toInt();
    }

    return {
      'totalSavedCentavos': totalSaved,
      'totalIOweCentavos': totalIOwe,
      'totalOwedToMeCentavos': totalOwedToMe,
      'subscriptionsDue7DaysCentavos': subscriptionsDue,
    };
  }

  /// Replaces transaction_history by combining the user's transaction sources.
  /// Returns a normalized list sorted newest-first.
  Future<List<Map<String, dynamic>>> getTransactionHistory(String uid) async {
    final result = <Map<String, dynamic>>[];

    final expenses = await _userCollection(uid, 'expenses').get();
    for (final doc in expenses.docs) {
      final d = doc.data();
      result.add({
        'id': doc.id,
        'type': 'EXPENSE',
        'amountCentavos': d['amountCentavos'],
        'description': d['description'],
        'category': d['category'],
        'occurredAt': _timestampDate(d, 'expenseAt'),
      });
    }

    final goals = await _userCollection(uid, 'savingsGoals').get();
    for (final goal in goals.docs) {
      final gd = goal.data();
      final contributions = await goal.reference
          .collection('contributions')
          .get();
      for (final contribution in contributions.docs) {
        final d = contribution.data();
        result.add({
          'id': contribution.id,
          'type': 'SAVINGS',
          'amountCentavos': d['amountCentavos'],
          'description': 'Saved to ${gd['goalName']}',
          'category': 'Savings',
          'occurredAt': _timestampDate(d, 'contributedAt'),
        });
      }
    }

    final utang = await _userCollection(uid, 'utang').get();
    for (final item in utang.docs) {
      final d = item.data();
      result.add({
        'id': item.id,
        'type': d['transactionType'] == 'Borrowed'
            ? 'UTANG_BORROWED'
            : 'UTANG_LENT',
        'amountCentavos': d['totalAmountCentavos'],
        'description': '${d['transactionType']}: ${d['personName']}',
        'category': 'Utang',
        'occurredAt': _timestampDate(d, 'createdAt'),
      });
      final payments = await item.reference.collection('payments').get();
      for (final payment in payments.docs) {
        final p = payment.data();
        result.add({
          'id': payment.id,
          'type': 'UTANG_PAYMENT',
          'amountCentavos': p['amountCentavos'],
          'description': 'Payment: ${d['personName']}',
          'category': 'Utang',
          'occurredAt': _timestampDate(p, 'paidAt'),
        });
      }
    }

    final subscriptions = await _userCollection(uid, 'subscriptions').get();
    for (final item in subscriptions.docs) {
      final d = item.data();
      final payments = await item.reference.collection('payments').get();
      for (final payment in payments.docs) {
        final p = payment.data();
        result.add({
          'id': payment.id,
          'type': 'SUBSCRIPTION_PAYMENT',
          'amountCentavos': p['amountCentavos'],
          'description': 'Subscription: ${d['subscriptionName']}',
          'category': 'Subscription',
          'occurredAt': _timestampDate(p, 'paidAt'),
        });
      }
    }

    result.sort(
      (a, b) =>
          (b['occurredAt'] as DateTime).compareTo(a['occurredAt'] as DateTime),
    );
    return result;
  }
}
