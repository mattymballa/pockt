import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────
// MOCK DATA / STATE
// TODO(BACKEND): This whole file is a stand-in for the real data layer.
// Replace `AppData` with a repository/provider (Firebase, Supabase, REST API,
// SQLite, etc.) and load/save everything below from there. Screens only call
// `data.update()` after changing something, so swapping the source is easy.
// ─────────────────────────────────────────────────────────────

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String fmtDate(DateTime d) => '${_months[d.month - 1]} ${d.day}';

String peso(double v) =>
    '₱${v.toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+\.)'), (m) => '${m[1]},')}';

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
  bool paid;
  Sub(this.name, this.amount, this.cycle, this.due, [this.paid = false]);
  String get unit => cycle == 'Weekly' ? '/ wk' : (cycle == 'Monthly' ? '/ mo' : '/ yr');
  double get monthly => cycle == 'Weekly' ? amount * 4 : (cycle == 'Monthly' ? amount : amount / 12);
  bool get dueSoon => !paid && due.difference(DateTime.now()).inDays <= 7;
}

class AppData extends ChangeNotifier {
  // TODO(BACKEND): fill from the logged-in user's profile.
  String name = 'Chloe Bernardo';
  String email = 'chloe.bernardo@ust.edu.ph';
  String get firstName => name.split(' ').first;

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
    Sub('Spotify Student Plan', 149, 'Monthly', DateTime.now().add(const Duration(days: 2))),
    Sub('Canva Pro Student', 1490, 'Annually', DateTime.now().add(const Duration(days: 12))),
    Sub('Apple iCloud+ Storage', 49, 'Monthly', DateTime.now().add(const Duration(days: 19))),
    Sub('ChatGPT Shared w/ Blockmates', 35, 'Weekly', DateTime.now().add(const Duration(days: 22))),
  ];

  // Derived values (these formulas can stay in the app or move to the server).
  double get spentToday => expenses.fold(0.0, (s, e) => s + e.amount);
  double get dailyLimit => allowance / kDays;
  double get remainingToday => dailyLimit - spentToday;
  double get remainingAllowance => allowance - spentBefore - spentToday;
  double get rawPct => dailyLimit == 0 ? 0 : spentToday / dailyLimit;

  void update() => notifyListeners();
}

final data = AppData();