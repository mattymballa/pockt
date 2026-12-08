// Main shell: top app bar + animated bottom navigation (used by screens 04, 06, 12)
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'data.dart';
import '../features/expenses/expenses_record.dart';
import '../features/expenses/services/expense_service.dart';
import 'package:flutter/material.dart';
import 'savings_goal.dart';
import 'theme.dart';
import 'widgets.dart';
import 'dashboard.dart';
import 'daily_spending_limit.dart';
import 'profile.dart';
import 'utang_tracker.dart';
import 'notifications.dart';
import '../features/allowance/services/allowance_service.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int i = 0;
  StreamSubscription? expenseSub;
  StreamSubscription? allowanceSub;

  @override
  void initState() {
    super.initState();
    data.expenses.clear();
    data.pastExpenses.clear();
    if (FirebaseAuth.instance.currentUser == null) {
      debugPrint('No Firebase user, so expenses were not loaded.');
      return;
    }
    allowanceSub = AllowanceService().getAllowances().listen((list) {
      if (list.isEmpty) {
        data.allowance = 0;
      } else {
        list.sort(
          (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
            a.createdAt ?? DateTime.now(),
          ),
        );
        data.allowance = list.first.totalAllowanceCentavos / 100;
        data.start = list.first.startDate;
        data.next = list.first.endDate;
      }
      data.update();
    }, onError: (e) => debugPrint('Load allowance failed: $e'));
    expenseSub = ExpenseService().getExpenses().listen((snapshot) {
      data.expenses.clear();
      data.pastExpenses.clear();
      final today = dayOnly(DateTime.now());
      for (final doc in snapshot.docs) {
        final r = ExpenseRecord.fromFirestore(doc);
        final e = Expense(
          r.description,
          r.amountCentavos / 100,
          fmtTime(r.expenseAt),
          id: r.id,
          expenseAt: r.expenseAt,
        );
        (dayOnly(r.expenseAt) == today ? data.expenses : data.pastExpenses).add(
          e,
        );
      }
      data.update();
    }, onError: (e) => debugPrint('Load expenses failed: $e'));
  }

  @override
  void dispose() {
    expenseSub?.cancel();
    allowanceSub?.cancel(); // add this
    super.dispose();
  }

  static const items = [
    [Icons.grid_view, 'Home'],
    [Icons.account_balance_wallet, 'Spending'],
    [Icons.savings, 'Savings'],
    [Icons.handshake, 'Utang'],
    [Icons.menu, 'More'],
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeTab(onTab: (n) => setState(() => i = n)),
      const SpendingTab(),
      const SavingsTab(),
      const UtangTab(),
      const ProfileTab(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'POCKT',
          style: ts(20, w: FontWeight.w800, c: C.royalPurple),
        ),
        actions: [
          // TODO(BACKEND): show a real unread-notifications count / open the notifications screen.
          IconButton(
            icon: const Icon(Icons.notifications_none),
            onPressed: () => go(
              context,
              NotificationsScreen(onSelectTab: (n) => setState(() => i = n)),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => i = 4),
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
              color: C.deepPurple.withOpacity(.06),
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

/// Placeholder for screens that aren't built yet (no longer used by the nav bar).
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
