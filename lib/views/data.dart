import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────
// MOCK DATA / STATE
// TODO(BACKEND): This whole file is a stand-in for the real data layer.
// Replace `AppData` with a repository/provider (Firebase, Supabase, REST API,
// SQLite, etc.) and load/save everything below from there. Screens only call
// `data.update()` after changing something, so swapping the source is easy.
// ─────────────────────────────────────────────────────────────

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

/// "Today" / "Yesterday" / "Mon, Oct 21"
String dayLabel(DateTime d) {
  final diff = dayOnly(DateTime.now()).difference(dayOnly(d)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return '${weekdays[d.weekday - 1].substring(0, 3)}, ${fmtDate(d)}';
}

/// ₱15k style label for tight spaces.
String shortPeso(double v) {
  if (v >= 1000) {
    final k = v / 1000;
    return '₱${k == k.roundToDouble() ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
  }
  return '₱${v.toStringAsFixed(0)}';
}

/// Expenses only store a time label ("12:45 PM"); turn it into today's DateTime.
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

DateTime _ago(int days, [int h = 12, int m = 0]) {
  final t = dayOnly(DateTime.now()).subtract(Duration(days: days));
  return DateTime(t.year, t.month, t.day, h, m);
}

DateTime _ahead(int days) => dayOnly(DateTime.now()).add(Duration(days: days));

/// Days left in the allowance cycle.
/// TODO(BACKEND): compute from `AppData.next` (next allowance date) instead of a constant.
const kDays = 7;

class Expense {
  String title;
  double amount;
  String time;
  Expense(this.title, this.amount, this.time);
}

class Sub {
  String name;
  double amount;
  String cycle; // Weekly | Monthly | Annually
  DateTime due;
  DateTime? paidOn; // set automatically whenever `paid` is switched on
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

// ───────────── Savings goals ─────────────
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

// ───────────── Utang (lent / borrowed) ─────────────
enum UtangStatus { pending, overdue, paid }

class UtangPayment {
  final double amount;
  final DateTime at;
  UtangPayment(this.amount, this.at);
}

class Utang {
  String person, note;
  bool lent; // true = Pina-utang (you lent), false = Inutang (you borrowed)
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

// ───────────── Transaction history entry (derived, see AppData.transactions) ─────────────
enum TxKind { expense, savings, utang, subscription, income }

class Txn {
  final String title, sub;
  final double amount; // negative = money out, positive = money in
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

  // TODO(BACKEND): allowance settings come from the database (per user).
  double allowance = 5000;
  double spentBefore = 1350; // spent earlier in the cycle (before today)
  DateTime start = DateTime.now().subtract(const Duration(days: 3));
  DateTime next = DateTime.now().add(const Duration(days: 4));

  // TODO(BACKEND): query today's expenses (WHERE user_id = ? AND date = today).
  final expenses = <Expense>[
    Expense('Jollibee Chickenjoy w/ Rice', 120, '12:45 PM'),
    Expense('LRT-1 Beep Card Reload', 80, '8:15 AM'),
  ];

  // TODO(BACKEND): load the user's subscriptions.
  final subs = <Sub>[
    Sub(
      'Spotify Student Plan',
      149,
      'Monthly',
      DateTime.now().add(const Duration(days: 2)),
    ),
    Sub(
      'Canva Pro Student',
      1490,
      'Annually',
      DateTime.now().add(const Duration(days: 12)),
    ),
    Sub(
      'Apple iCloud+ Storage',
      49,
      'Monthly',
      DateTime.now().add(const Duration(days: 19)),
    ),
    Sub(
      'ChatGPT Shared w/ Blockmates',
      35,
      'Weekly',
      DateTime.now().add(const Duration(days: 22)),
    ),
  ];

  // TODO(BACKEND): load the user's savings goals (and their deposit history).
  final goals = <Goal>[
    Goal(
        'ELYU 2027',
        'Barkada & Trip',
        Icons.beach_access,
        9500,
        15000,
        _ahead(52),
      )
      ..deposits.addAll([
        Deposit(500, _ago(2, 18)),
        Deposit(1000, _ago(9, 9, 30)),
      ]),
    Goal(
      'Concert Ticket w/ Barkada',
      'Events & Life',
      Icons.confirmation_number,
      3250,
      4500,
      _ahead(27),
    )..deposits.add(Deposit(750, _ago(5, 20))),
    Goal('Emergency Fund', 'Safety Net', Icons.shield, 1000, 5000, _ahead(80))
      ..deposits.add(Deposit(250, _ago(1, 19, 30))),
    Goal(
      'Thesis Laptop Fund',
      'Acad & Gear',
      Icons.laptop_mac,
      28000,
      28000,
      _ago(50),
      completedOn: _ago(50, 10),
    )..deposits.add(Deposit(2000, _ago(52, 11))),
  ];

  // TODO(BACKEND): load the user's utang / inutang records and their payments.
  final utang = <Utang>[
    Utang('Ludwig Calayo', true, 'Thesis Book & Printing', 500, _ago(4))
      ..payments.add(UtangPayment(200, _ago(10, 14))),
    Utang('Cedrick Eusebio', false, 'Classmate / Barkada', 300, _ahead(8)),
    Utang('Matt Ymballa', true, 'Milk Tea Treat', 120, _ago(9))
      ..payments.add(UtangPayment(120, _ago(6, 13))),
  ];

  // TODO(BACKEND): older expenses / income. Transaction History reads from the
  // transactions table (today's expenses, savings deposits, utang payments and
  // paid subscriptions are already merged in automatically by `transactions`).
  final archive = <Txn>[
    Txn(
      'Milk Tea w/ Barkada',
      'Expense',
      -95,
      _ago(1, 16, 30),
      TxKind.expense,
      Icons.fastfood,
    ),
    Txn(
      'Photocopy & Printing',
      'Expense',
      -60,
      _ago(1, 10, 10),
      TxKind.expense,
      Icons.receipt_long,
    ),
    Txn(
      'Jeepney & MRT Fare',
      'Expense',
      -48,
      _ago(2, 7, 45),
      TxKind.expense,
      Icons.directions_subway,
    ),
    Txn(
      'Allowance (Baon)',
      'Weekly baon',
      5000,
      _ago(3, 8),
      TxKind.income,
      Icons.account_balance_wallet,
    ),
    Txn(
      'Canteen Lunch',
      'Expense',
      -110,
      _ago(3, 12, 15),
      TxKind.expense,
      Icons.fastfood,
    ),
    Txn(
      'Notebook & Pens',
      'Expense',
      -145,
      _ago(4, 14, 20),
      TxKind.expense,
      Icons.receipt_long,
    ),
    Txn(
      'Grab to Campus',
      'Expense',
      -180,
      _ago(5, 6, 50),
      TxKind.expense,
      Icons.directions_subway,
    ),
  ];

  // Derived values (these formulas can stay in the app or move to the server).
  double get spentToday => expenses.fold(0.0, (s, e) => s + e.amount);
  double get dailyLimit => allowance / kDays;
  double get remainingToday => dailyLimit - spentToday;
  double get remainingAllowance => allowance - spentBefore - spentToday;
  double get rawPct => dailyLimit == 0 ? 0 : spentToday / dailyLimit;

  // ── Savings ──
  List<Goal> get activeGoals =>
      goals.where((g) => !g.done).toList()
        ..sort((a, b) => a.due.compareTo(b.due));
  List<Goal> get sortedGoals => [...activeGoals, ...goals.where((g) => g.done)];
  Goal? get topGoal => activeGoals.isEmpty ? null : activeGoals.first;
  double get goalsSaved => activeGoals.fold(0.0, (s, g) => s + g.saved);
  double get goalsTarget => activeGoals.fold(0.0, (s, g) => s + g.target);
  double get savedThisWeek {
    final cut = DateTime.now().subtract(const Duration(days: 7));
    return goals.fold(
      0.0,
      (s, g) =>
          s +
          g.deposits
              .where((d) => d.at.isAfter(cut))
              .fold(0.0, (a, d) => a + d.amount),
    );
  }

  // ── Utang ──
  List<Utang> get activeUtang => utang.where((u) => !u.isPaid).toList();
  double get toCollect => activeUtang
      .where((u) => u.lent)
      .fold(0.0, (s, u) => s + u.balance); // Maniningil
  double get toPay => activeUtang
      .where((u) => !u.lent)
      .fold(0.0, (s, u) => s + u.balance); // Babayaran

  /// Everything that moved money, newest first. Built from the other lists so
  /// editing/deleting an expense, depositing to a goal, paying utang or paying a
  /// bill is reflected in Transaction History automatically.
  /// TODO(BACKEND): replace with a single query on the transactions table.
  List<Txn> get transactions => <Txn>[
    for (final e in expenses)
      Txn(
        e.title,
        'Expense',
        -e.amount,
        clockToday(e.time),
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
    for (final s in subs)
      if (s.paidOn != null)
        Txn(
          s.name,
          'Subscription • ${s.cycle}',
          -s.amount,
          s.paidOn!,
          TxKind.subscription,
          Icons.credit_card,
        ),
    ...archive,
  ]..sort((a, b) => b.at.compareTo(a.at));

  void update() => notifyListeners();
}

final data = AppData();
