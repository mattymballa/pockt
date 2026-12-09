import 'package:flutter/material.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

String fmtDate(DateTime d) => '${_months[d.month - 1]} ${d.day}';

String peso(double v) =>
    '₱${v.toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+\.)'), (m) => '${m[1]},')}';

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String fmtFull(DateTime d) => '${fmtDate(d)}, ${d.year}';

String fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String dayLabel(DateTime d) {
  final diff = dayOnly(DateTime.now()).difference(dayOnly(d)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return '${weekdays[d.weekday - 1].substring(0, 3)}, ${fmtDate(d)}';
}

String shortPeso(double v) {
  if (v >= 1000) {
    final k = v / 1000;
    return '₱${k == k.roundToDouble() ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
  }
  return '₱${v.toStringAsFixed(0)}';
}

DateTime clockToday(String label) {
  final now = DateTime.now();
  final m = RegExp(r'(\d{1,2})\s*:\s*(\d{2})\s*([AaPp])?').firstMatch(label);

  if (m == null) return now;

  var h = int.parse(m[1]!);
  final min = int.parse(m[2]!);
  final ap = m[3]?.toLowerCase();

  if (ap == 'p' && h < 12) h += 12;
  if (ap == 'a' && h == 12) h = 0;

  return DateTime(now.year, now.month, now.day, h % 24, min);
}

/// Current day is included in the remaining allowance days.
int get kDays {
  final difference = dayOnly(
    data.next,
  ).difference(dayOnly(DateTime.now())).inDays;
  return difference < 1 ? 1 : difference;
}

class Expense {
  String? id;
  String title;
  double amount;
  String time;
  DateTime expenseAt;

  Expense(this.title, this.amount, this.time, {this.id, DateTime? expenseAt})
    : expenseAt = expenseAt ?? DateTime.now();
}

class Sub {
  String name;
  double amount;
  String cycle;
  DateTime due;
  DateTime? paidOn;

  Sub(this.name, this.amount, this.cycle, this.due, [bool paid = false]) {
    if (paid) paidOn = DateTime.now();
  }

  bool get paid => paidOn != null;

  set paid(bool v) => paidOn = v ? DateTime.now() : null;

  String get unit =>
      cycle == 'Weekly' ? '/ wk' : (cycle == 'Monthly' ? '/ mo' : '/ yr');

  double get monthly => cycle == 'Weekly'
      ? amount * 4
      : (cycle == 'Monthly' ? amount : amount / 12);

  bool get dueSoon => !paid && due.difference(DateTime.now()).inDays <= 7;
}

class Deposit {
  final double amount;
  final DateTime at;

  Deposit(this.amount, this.at);
}

class Goal {
  String name, category;
  IconData icon;
  double saved, target;
  DateTime due;
  DateTime? completedOn;

  final deposits = <Deposit>[];

  Goal(
    this.name,
    this.category,
    this.icon,
    this.saved,
    this.target,
    this.due, {
    this.completedOn,
  });

  bool get done => saved >= target - .005;

  double get remaining => done ? 0 : target - saved;

  double get pct =>
      target <= 0 ? 0.0 : (saved / target).clamp(0.0, 1.0).toDouble();

  int get daysLeft => dayOnly(due).difference(dayOnly(DateTime.now())).inDays;
}

enum UtangStatus { pending, overdue, paid }

class UtangPayment {
  final double amount;
  final DateTime at;

  UtangPayment(this.amount, this.at);
}

class Utang {
  String person, note;
  bool lent;
  double original;
  DateTime due;

  final payments = <UtangPayment>[];

  Utang(this.person, this.lent, this.note, this.original, this.due);

  double get paid => payments.fold(0.0, (s, p) => s + p.amount);

  double get balance => original - paid < 0 ? 0.0 : original - paid;

  bool get isPaid => balance <= .005;

  DateTime? get settledOn =>
      isPaid && payments.isNotEmpty ? payments.last.at : null;

  UtangStatus get status => isPaid
      ? UtangStatus.paid
      : (dayOnly(due).isBefore(dayOnly(DateTime.now()))
            ? UtangStatus.overdue
            : UtangStatus.pending);

  String get initials {
    final p = person
        .trim()
        .split(RegExp(r'\s+'))
        .where((x) => x.isNotEmpty)
        .toList();

    if (p.isEmpty) return '?';

    return p.length == 1
        ? p.first[0].toUpperCase()
        : (p.first[0] + p.last[0]).toUpperCase();
  }
}

enum TxKind { expense, savings, utang, subscription, income }

class Txn {
  final String title, sub;
  final double amount;
  final DateTime at;
  final TxKind kind;
  final IconData icon;

  Txn(this.title, this.sub, this.amount, this.at, this.kind, this.icon);

  static IconData expenseIcon(String title) {
    final t = title.toLowerCase();

    if (['lrt', 'mrt', 'beep', 'fare', 'jeep', 'grab', 'bus'].any(t.contains)) {
      return Icons.directions_subway;
    }

    if ([
      'jollibee',
      'lunch',
      'kain',
      'tea',
      'coffee',
      'rice',
      'food',
      'meal',
      'snack',
      'canteen',
    ].any(t.contains)) {
      return Icons.fastfood;
    }

    return Icons.receipt_long;
  }
}

class AppData extends ChangeNotifier {
  String name = '';
  String email = '';

  String get firstName {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Student';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  void setUserProfile({required String userName, required String userEmail}) {
    name = userName.trim();
    email = userEmail.trim();
    notifyListeners();
  }

  void clearUserProfile() {
    name = '';
    email = '';
    notifyListeners();
  }

  // Allowance
  String? allowanceId;
  double allowance = 0;

  DateTime start = DateTime.now();
  DateTime next = DateTime.now();

  // Expenses
  final expenses = <Expense>[];
  final pastExpenses = <Expense>[];

  double get spentBefore => pastExpenses
      .where((e) => !e.expenseAt.isBefore(dayOnly(start)))
      .fold(0.0, (sum, e) => sum + e.amount);

  double savingsContributions = 0;

  // Firestore-backed records; populated by MainShell.
  final subs = <Sub>[];
  final goals = <Goal>[];
  final utang = <Utang>[];
  final archive = <Txn>[];

  double get spentToday => expenses.fold(0.0, (sum, e) => sum + e.amount);

  double get dailyLimit {
    final remaining =
        allowance - spentBefore - spentToday - savingsContributions;
    return remaining > 0 ? remaining / kDays : 0;
  }

  double get remainingToday => dailyLimit - spentToday;

  double get remainingAllowance =>
      allowance - spentBefore - spentToday - savingsContributions;

  double get rawPct => dailyLimit <= 0 ? 0 : spentToday / dailyLimit;

  List<Goal> get activeGoals =>
      goals.where((g) => !g.done).toList()
        ..sort((a, b) => a.due.compareTo(b.due));

  List<Goal> get sortedGoals => [...activeGoals, ...goals.where((g) => g.done)];

  Goal? get topGoal => activeGoals.isEmpty ? null : activeGoals.first;

  double get goalsSaved => activeGoals.fold(0.0, (sum, g) => sum + g.saved);

  double get goalsTarget => activeGoals.fold(0.0, (sum, g) => sum + g.target);

  double get savedThisWeek {
    final cut = DateTime.now().subtract(const Duration(days: 7));
    return goals.fold(
      0.0,
      (sum, g) =>
          sum +
          g.deposits
              .where((d) => d.at.isAfter(cut))
              .fold(0.0, (a, d) => a + d.amount),
    );
  }

  List<Utang> get activeUtang => utang.where((u) => !u.isPaid).toList();

  double get toCollect =>
      activeUtang.where((u) => u.lent).fold(0.0, (sum, u) => sum + u.balance);

  double get toPay =>
      activeUtang.where((u) => !u.lent).fold(0.0, (sum, u) => sum + u.balance);

  List<Txn> get transactions => <Txn>[
    for (final e in [...expenses, ...pastExpenses])
      Txn(
        e.title,
        'Expense',
        -e.amount,
        e.expenseAt,
        TxKind.expense,
        Txn.expenseIcon(e.title),
      ),
    for (final g in goals)
      for (final d in g.deposits)
        Txn(
          'Saved to ${g.name}',
          'Savings contribution',
          -d.amount,
          d.at,
          TxKind.savings,
          Icons.savings,
        ),
    for (final u in utang)
      for (final p in u.payments)
        if (u.lent)
          Txn(
            'Payment from ${u.person}',
            'Utang repaid',
            p.amount,
            p.at,
            TxKind.utang,
            Icons.payments,
          )
        else
          Txn(
            'Paid ${u.person}',
            'Inutang payment',
            -p.amount,
            p.at,
            TxKind.utang,
            Icons.call_made,
          ),
    ...archive,
  ]..sort((a, b) => b.at.compareTo(a.at));

  void update() => notifyListeners();
}

final data = AppData();
