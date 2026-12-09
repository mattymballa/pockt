import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../features/allowance/services/allowance_service.dart';
import '../features/expenses/expenses_record.dart';
import '../features/expenses/services/expense_service.dart';
import '../features/savings/savings_contribution.dart' as savings_model;
import '../features/savings/savings_goal.dart';
import '../features/savings/services/savings_service.dart';
import '../features/utang/utang_payment.dart' as utang_model;
import '../features/utang/utang_record.dart';
import '../features/utang/services/utang_service.dart';
import '../features/subscriptions/subscription_record.dart';
import '../features/subscriptions/services/subscription_service.dart';
import '../features/notifications/services/notification_preferences_service.dart';
import '../features/notifications/services/notification_service.dart';

import 'data.dart';
import 'dashboard.dart';
import 'daily_spending_limit.dart';
import 'notifications.dart';
import 'profile.dart';
import 'savings_goal.dart';
import 'subscription_tracker.dart';
import 'theme.dart';
import 'utang_tracker.dart';
import 'widgets.dart';

class _ScheduledNotification {
  final int id;
  final String title;
  final String body;
  final DateTime date;

  const _ScheduledNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.date,
  });
}

class _MainShellState extends State<MainShell> {
  int i = 0;

  StreamSubscription? expenseSub;
  StreamSubscription? allowanceSub;
  StreamSubscription? savingsGoalsSub;
  StreamSubscription? utangSub;
  StreamSubscription? subscriptionsSub;

  final Map<String, StreamSubscription<List<savings_model.SavingsContribution>>>
  contributionSubs = {};

  final Map<String, List<savings_model.SavingsContribution>>
  contributionsByGoal = {};

  final Map<String, StreamSubscription<List<utang_model.UtangPayment>>>
  utangPaymentSubs = {};

  final Map<String, List<utang_model.UtangPayment>> paymentsByUtang = {};

  final Map<String, double> previousGoalProgress = {};

  List<SavingsGoal> firestoreGoals = [];

  bool _hasSavingsBaseline = false;
  bool _hasSpendingBaseline = false;
  double _previousSpendingRatio = 0;

  static const int _utangNotificationBase = 1000000000;
  static const int _subscriptionNotificationBase = 1100000000;
  static const int _savingsNotificationBase = 1200000000;
  static const int _overspendingNotificationBase = 1300000000;
  static const int _notificationRange = 100000000;

  final _notificationService = NotificationService.instance;
  final _preferencesService = NotificationPreferencesService();

  @override
  void initState() {
    super.initState();

    _resetFinancialData();

    if (FirebaseAuth.instance.currentUser == null) {
      debugPrint('No Firebase user. Financial records were not loaded.');
      return;
    }

    _initializeNotifications();

    _listenToAllowance();
    _listenToExpenses();
    _listenToSavings();
    _listenToUtang();
    _listenToSubscriptions();
  }

  Future<void> _initializeNotifications() async {
    try {
      await _notificationService.initialize();
      await _notificationService.requestPermission();
    } catch (e) {
      debugPrint('Notification initialization failed: $e');
    }
  }

  int _stableNotificationId(int base, String value) {
    // Stable FNV-1a hash so scheduled notification IDs survive app restarts.
    var hash = 2166136261;

    for (final byte in value.codeUnits) {
      hash ^= byte;
      hash = (hash * 16777619) & 0x7fffffff;
    }

    return base + (hash % _notificationRange);
  }

  DateTime _atNineAm(DateTime date) {
    return DateTime(date.year, date.month, date.day, 9);
  }

  Future<Map<String, bool>> _getNotificationPreferences() async {
    try {
      return await _preferencesService.getPreferences();
    } catch (e) {
      debugPrint('Could not load notification preferences: $e');
      return NotificationPreferencesService.defaults;
    }
  }

  Future<void> _syncScheduledCategory(
    int base,
    List<_ScheduledNotification> notifications,
  ) async {
    try {
      final expectedIds = notifications.map((n) => n.id).toSet();
      final pending = await _notificationService.getPending();

      for (final notification in pending) {
        final id = notification.id;

        if (id >= base &&
            id < base + _notificationRange &&
            !expectedIds.contains(id)) {
          await _notificationService.cancel(id);
        }
      }

      for (final notification in notifications) {
        await _notificationService.schedule(
          id: notification.id,
          title: notification.title,
          body: notification.body,
          scheduledDate: notification.date,
        );
      }
    } catch (e) {
      debugPrint('Could not synchronize scheduled notifications: $e');
    }
  }

  Future<void> _syncUtangReminders(List<UtangRecord> records) async {
    final preferences = await _getNotificationPreferences();
    final notifications = <_ScheduledNotification>[];

    if (preferences['utangReminders'] == true) {
      for (final record in records) {
        final dueDate = record.dueDate;
        final balance = record.outstandingBalanceCentavos;

        if (dueDate == null || balance <= 0 || record.isSettled) {
          continue;
        }

        final person = record.personName.trim().isEmpty
            ? 'your contact'
            : record.personName;

        final description = record.isLent
            ? 'Payment from $person is due'
            : 'Your payment to $person is due';

        final reminderDate = _atNineAm(
          dueDate.subtract(const Duration(days: 1)),
        );

        final dueDateReminder = _atNineAm(dueDate);

        notifications.add(
          _ScheduledNotification(
            id: _stableNotificationId(
              _utangNotificationBase,
              '${record.id}_before',
            ),
            title: 'Utang reminder',
            body: '$description tomorrow.',
            date: reminderDate,
          ),
        );

        notifications.add(
          _ScheduledNotification(
            id: _stableNotificationId(
              _utangNotificationBase,
              '${record.id}_due',
            ),
            title: 'Utang due today',
            body: '$description today.',
            date: dueDateReminder,
          ),
        );
      }
    }

    await _syncScheduledCategory(_utangNotificationBase, notifications);
  }

  Future<void> _syncSubscriptionReminders(
    List<SubscriptionRecord> records,
  ) async {
    final preferences = await _getNotificationPreferences();
    final notifications = <_ScheduledNotification>[];

    if (preferences['subscriptionReminders'] == true) {
      for (final record in records) {
        if (!record.isActive) continue;

        final reminderDate = _atNineAm(
          record.nextDueDate.subtract(const Duration(days: 1)),
        );

        notifications.add(
          _ScheduledNotification(
            id: _stableNotificationId(_subscriptionNotificationBase, record.id),
            title: 'Subscription renewal reminder',
            body:
                '${record.subscriptionName} renews tomorrow. '
                'Prepare ₱${(record.paymentAmountCentavos / 100).toStringAsFixed(2)}.',
            date: reminderDate,
          ),
        );
      }
    }

    await _syncScheduledCategory(_subscriptionNotificationBase, notifications);
  }

  Future<void> _checkOverspending() async {
    final preferences = await _getNotificationPreferences();

    if (preferences['overspendingWarnings'] != true) {
      _hasSpendingBaseline = true;
      _previousSpendingRatio = data.rawPct;
      return;
    }

    final currentRatio = data.rawPct;

    if (!_hasSpendingBaseline) {
      _hasSpendingBaseline = true;
      _previousSpendingRatio = currentRatio;
      return;
    }

    final crossedThreshold =
        _previousSpendingRatio < 0.8 && currentRatio >= 0.8;

    _previousSpendingRatio = currentRatio;

    if (!crossedThreshold) return;

    final today = dayOnly(DateTime.now());
    final id = _stableNotificationId(
      _overspendingNotificationBase,
      '${today.year}-${today.month}-${today.day}',
    );

    try {
      await _notificationService.showNow(
        id: id,
        title: 'Spending limit warning',
        body:
            'You have used at least 80% of your daily spending limit. '
            'Keep track of your remaining budget!',
      );
    } catch (e) {
      debugPrint('Overspending notification failed: $e');
    }
  }

  Future<void> _checkSavingsMilestones() async {
    final preferences = await _getNotificationPreferences();

    if (!_hasSavingsBaseline) {
      for (final goal in data.goals) {
        previousGoalProgress[goal.name] = goal.pct;
      }

      _hasSavingsBaseline = true;
      return;
    }

    if (preferences['savingsGoalAlerts'] != true) {
      for (final goal in data.goals) {
        previousGoalProgress[goal.name] = goal.pct;
      }
      return;
    }

    const milestones = <double>[0.25, 0.50, 0.75, 1.0];

    for (final goal in data.goals) {
      final current = goal.pct;
      final previous = previousGoalProgress[goal.name] ?? current;

      for (final milestone in milestones) {
        if (previous < milestone && current >= milestone) {
          final percentage = (milestone * 100).round();

          final id = _stableNotificationId(
            _savingsNotificationBase,
            '${goal.name}_$percentage',
          );

          try {
            await _notificationService.showNow(
              id: id,
              title: 'Savings goal milestone!',
              body:
                  '${goal.name} has reached $percentage% of its target. '
                  'Keep it up!',
            );
          } catch (e) {
            debugPrint('Savings notification failed: $e');
          }
        }
      }

      previousGoalProgress[goal.name] = current;
    }
  }

  void _resetFinancialData() {
    data.allowanceId = null;
    data.allowance = 0;
    data.expenses.clear();
    data.pastExpenses.clear();
    data.savingsContributions = 0;

    data.goals.clear();
    data.utang.clear();
    data.subs.clear();

    contributionsByGoal.clear();
    paymentsByUtang.clear();
    firestoreGoals.clear();
    previousGoalProgress.clear();

    _hasSavingsBaseline = false;
    _hasSpendingBaseline = false;
  }

  void _listenToAllowance() {
    allowanceSub = AllowanceService().getAllowances().listen(
      (list) {
        if (list.isEmpty) {
          data.allowanceId = null;
          data.allowance = 0;
          data.start = DateTime.now();
          data.next = DateTime.now();
        } else {
          list.sort(
            (a, b) => (b.createdAt ?? DateTime(1970)).compareTo(
              a.createdAt ?? DateTime(1970),
            ),
          );

          final current = list.first;

          data.allowanceId = current.id;
          data.allowance = current.totalAllowanceCentavos / 100;
          data.start = current.startDate;
          data.next = current.endDate;
        }

        _updateSavingsContributions();
        data.update();
      },
      onError: (e) {
        debugPrint('Load allowance failed: $e');
      },
    );
  }

  void _listenToExpenses() {
    expenseSub = ExpenseService().getExpenses().listen(
      (snapshot) {
        data.expenses.clear();
        data.pastExpenses.clear();

        final today = dayOnly(DateTime.now());

        for (final doc in snapshot.docs) {
          final record = ExpenseRecord.fromFirestore(doc);

          final expense = Expense(
            record.description,
            record.amountCentavos / 100,
            fmtTime(record.expenseAt),
            id: record.id,
            expenseAt: record.expenseAt,
          );

          if (dayOnly(record.expenseAt) == today) {
            data.expenses.add(expense);
          } else {
            data.pastExpenses.add(expense);
          }
        }

        data.update();
        _checkOverspending();
      },
      onError: (e) {
        debugPrint('Load expenses failed: $e');
      },
    );
  }

  void _listenToSavings() {
    savingsGoalsSub = SavingsService().watchSavingsGoals().listen(
      (goals) {
        firestoreGoals = goals;

        final goalIds = goals.map((goal) => goal.id).toSet();

        final removedIds = contributionSubs.keys
            .where((id) => !goalIds.contains(id))
            .toList();

        for (final id in removedIds) {
          contributionSubs.remove(id)?.cancel();
          contributionsByGoal.remove(id);
        }

        for (final goal in goals) {
          if (contributionSubs.containsKey(goal.id)) continue;

          contributionSubs[goal.id] = SavingsService()
              .watchContributions(goal.id)
              .listen(
                (contributions) {
                  contributionsByGoal[goal.id] = contributions;
                  _refreshSavingsGoals();
                  _updateSavingsContributions();
                  _checkSavingsMilestones();
                  data.update();
                },
                onError: (e) {
                  debugPrint('Load contributions for ${goal.id} failed: $e');
                },
              );
        }

        _refreshSavingsGoals();
        _updateSavingsContributions();
        _checkSavingsMilestones();
        data.update();
      },
      onError: (e) {
        debugPrint('Load savings goals failed: $e');
      },
    );
  }

  void _refreshSavingsGoals() {
    data.goals
      ..clear()
      ..addAll(
        firestoreGoals.map((record) {
          final contributions = contributionsByGoal[record.id] ?? [];

          final goal = Goal(
            record.goalName,
            'Savings',
            Icons.savings,
            record.currentBalanceCentavos / 100,
            record.targetAmountCentavos / 100,
            record.deadline ?? record.createdAt,
            completedOn: record.isCompleted && contributions.isNotEmpty
                ? contributions.first.contributedAt
                : null,
          );

          for (final contribution in contributions) {
            goal.deposits.add(
              Deposit(
                contribution.amountCentavos / 100,
                contribution.contributedAt,
              ),
            );
          }

          return goal;
        }),
      );
  }

  void _updateSavingsContributions() {
    final cycleStart = dayOnly(data.start);
    final cycleEnd = dayOnly(data.next);

    double total = 0;

    for (final contributions in contributionsByGoal.values) {
      for (final contribution in contributions) {
        final contributedAt = dayOnly(contribution.contributedAt);

        if (!contributedAt.isBefore(cycleStart) &&
            !contributedAt.isAfter(cycleEnd)) {
          total += contribution.amountCentavos / 100;
        }
      }
    }

    data.savingsContributions = total;
  }

  void _listenToUtang() {
    utangSub = UtangService().watchUtangRecords().listen(
      (records) {
        final recordIds = records.map((record) => record.id).toSet();

        final removedIds = utangPaymentSubs.keys
            .where((id) => !recordIds.contains(id))
            .toList();

        for (final id in removedIds) {
          utangPaymentSubs.remove(id)?.cancel();
          paymentsByUtang.remove(id);
        }

        for (final record in records) {
          if (utangPaymentSubs.containsKey(record.id)) continue;

          utangPaymentSubs[record.id] = UtangService()
              .watchPayments(record.id)
              .listen(
                (payments) {
                  paymentsByUtang[record.id] = payments;
                  _refreshUtang(records);
                  data.update();
                },
                onError: (e) {
                  debugPrint('Load Utang payments for ${record.id} failed: $e');
                },
              );
        }

        _refreshUtang(records);
        _syncUtangReminders(records);
        data.update();
      },
      onError: (e) {
        debugPrint('Load Utang records failed: $e');
      },
    );
  }

  void _refreshUtang(List<UtangRecord> records) {
    data.utang
      ..clear()
      ..addAll(
        records.map((record) {
          final utang = Utang(
            record.personName,
            record.isLent,
            record.description ?? '',
            record.totalAmountCentavos / 100,
            record.dueDate ?? record.createdAt,
          );

          final payments = [...(paymentsByUtang[record.id] ?? [])]
            ..sort((a, b) => a.paidAt.compareTo(b.paidAt));

          for (final payment in payments) {
            utang.payments.add(
              UtangPayment(payment.amountCentavos / 100, payment.paidAt),
            );
          }

          return utang;
        }),
      );
  }

  void _listenToSubscriptions() {
    subscriptionsSub = SubscriptionService()
        .watchSubscriptions(activeOnly: true)
        .listen(
          (records) {
            data.subs
              ..clear()
              ..addAll(
                records.map((record) {
                  final sub = Sub(
                    record.subscriptionName,
                    record.paymentAmountCentavos / 100,
                    record.billingCycle,
                    record.nextDueDate,
                  );

                  if (record.isPaid) {
                    sub.paidOn = record.lastPaidAt ?? DateTime.now();
                  }

                  return sub;
                }),
              );

            _syncSubscriptionReminders(records);
            data.update();
          },
          onError: (e) {
            debugPrint('Load subscriptions failed: $e');
          },
        );
  }

  @override
  void dispose() {
    expenseSub?.cancel();
    allowanceSub?.cancel();
    savingsGoalsSub?.cancel();
    utangSub?.cancel();
    subscriptionsSub?.cancel();

    for (final subscription in contributionSubs.values) {
      subscription.cancel();
    }

    for (final subscription in utangPaymentSubs.values) {
      subscription.cancel();
    }

    contributionSubs.clear();
    utangPaymentSubs.clear();

    super.dispose();
  }

  static const items = [
    [Icons.grid_view, 'Home'],
    [Icons.account_balance_wallet, 'Spending'],
    [Icons.savings, 'Savings'],
    [Icons.handshake, 'Utang'],
    [Icons.credit_card, 'Subs'],
    [Icons.menu, 'More'],
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeTab(onTab: (n) => setState(() => i = n)),
      const SpendingTab(),
      const SavingsTab(),
      const UtangTab(),
      const SubscriptionsScreen(),
      const ProfileTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'POCKT',
          style: ts(20, w: FontWeight.w800, c: C.royalPurple),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none),
            onPressed: () => go(
              context,
              NotificationsScreen(onSelectTab: (n) => setState(() => i = n)),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => i = 5),
            child: const Padding(
              padding: EdgeInsets.only(right: 12),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: C.softLavender,
                child: Icon(Icons.person, color: C.deepPurple, size: 20),
              ),
            ),
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOut,
        child: KeyedSubtree(key: ValueKey(i), child: pages[i]),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: C.background,
          border: const Border(top: BorderSide(color: C.lightLavender)),
          boxShadow: [
            BoxShadow(
              color: C.deepPurple.withValues(alpha: .06),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: [
                for (int n = 0; n < items.length; n++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => i = n),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                            width: i == n ? 52 : 36,
                            height: 30,
                            decoration: BoxDecoration(
                              color: i == n
                                  ? C.lightLavender
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              items[n][0] as IconData,
                              size: 22,
                              color: i == n ? C.royalPurple : C.bodyText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[n][1] as String,
                            style: ts(
                              11,
                              w: i == n ? FontWeight.w700 : FontWeight.w500,
                              c: i == n ? C.royalPurple : C.bodyText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class ComingSoon extends StatelessWidget {
  final String title;
  final IconData icon;

  const ComingSoon(this.title, this.icon, {super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Dot(icon, size: 64, bg: C.lightLavender, fg: C.royalPurple),
        const SizedBox(height: 12),
        Text(
          title,
          style: ts(18, w: FontWeight.w700, c: C.deepPurple),
        ),
        Text('Coming soon', style: ts(13, c: C.bodyText)),
      ],
    ),
  );
}
