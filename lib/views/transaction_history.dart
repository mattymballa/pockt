import 'package:flutter/material.dart';

// ===========================================================================
// NOTE FOR BACKEND / INTEGRATION
// ---------------------------------------------------------------------------
// This screen is currently a UI prototype. NONE of it is connected to the
// database yet. All data is hardcoded or held in local widget state and is
// lost on restart. Items that still need proper integration are marked with
// `TODO(backend)` throughout this file:
//
//   1. Transaction list    -> load from DB (GET transactions for the logged-in
//                             user, newest first: id, title, category,
//                             sub-label, signed amount, timestamp)
//   2. Pagination          -> only a small demo list exists. Real history needs
//                             paging / infinite scroll (e.g. 20 per request)
//   3. Search              -> currently filters the loaded demo list on the
//                             device. For real data, send the query to the API
//   4. Category filters    -> currently filtered on the device. For real data,
//                             send the selected category to the API
//   5. Date grouping       -> "Today" / "Yesterday" labels are computed from
//                             the device clock. Use the user's timezone and
//                             consider doing the grouping server-side
//   6. Amount sign/colour  -> derived from the sign of the demo amount. The DB
//                             should store direction (money in / money out)
//   7. Categories          -> this screen merges four sources (daily expenses,
//                             savings deposits, utang payments, subscription
//                             charges). Decide whether they live in one
//                             transactions table or are combined by the API
//   8. Tap / detail view   -> rows are not tappable yet. Add a detail view,
//                             and edit / delete if those are allowed
//   9. Header (profile initials, notification badge) and bottom-nav routing
//  10. Loading / error / empty states (only a basic "no results" state exists)
//
// Money values are `double` for the prototype. Consider integer centavos or a
// Decimal type once real data is used.
// ===========================================================================

void main() => runApp(const HistoryApp());

// ---------------------------------------------------------------------------
// Colors
// ---------------------------------------------------------------------------
class HistoryColors {
  static const primary = Color(0xFF5E17EB);
  static const primaryDark = Color(0xFF4510B8);
  static const primaryLight = Color(0xFFF4F1FD);
  static const borderSoft = Color(0xFFE1DBFF);
  static const textDark = Color(0xFF1E1B4B);
  static const textMuted = Color(0xFF64748B);
  static const incomeGreen = Color(0xFF16A34A);
  static const expenseRed = Color(0xFFDC2626);
  static const background = Color(0xFFFAF8FF);
}

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------
enum TxCategory { expense, savings, utang, subscription }

class HistoryTransaction {
  const HistoryTransaction({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.category,
    required this.dateTime,
  });

  final String title;
  final String subtitle; // e.g. "Daily Expense", "Utang (Repayment)"
  final double amount; // positive = money in, negative = money out
  final TxCategory category;
  final DateTime dateTime;

  bool get isIncome => amount >= 0;
}

String _group(String digits) => digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// Signed peso amount with centavos, e.g. "+₱500.00" / "-₱120.00".
String signedPeso(double v) {
  final parts = v.abs().toStringAsFixed(2).split('.');
  return '${v >= 0 ? '+' : '-'}₱${_group(parts[0])}.${parts[1]}';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String formatLongDate(DateTime d) => '${_months[d.month - 1]} ${d.day}, ${d.year}';

String formatTime(DateTime d) {
  final hour12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '$hour12:$minute ${d.hour >= 12 ? 'PM' : 'AM'}';
}

DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

// TODO(backend): group labels use the device clock. Use the user's timezone.
String groupLabel(DateTime day) {
  final today = _dayOnly(DateTime.now());
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today, ${formatLongDate(day)}';
  if (diff == 1) return 'Yesterday, ${formatLongDate(day)}';
  return formatLongDate(day);
}

// ---------------------------------------------------------------------------
// App
// ---------------------------------------------------------------------------
class HistoryApp extends StatelessWidget {
  const HistoryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POCKT',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: HistoryColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: HistoryColors.primary),
        // To use Plus Jakarta Sans, add the google_fonts package and set:
        // textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      ),
      home: const TransactionHistoryScreen(),
    );
  }
}

// ---------------------------------------------------------------------------
// Transaction History screen
// ---------------------------------------------------------------------------
class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  State<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  int _navIndex = 4;
  TxCategory? _filter; // null = All
  final _searchCtrl = TextEditingController();
  String _query = '';

  // TODO(backend): DEMO DATA ONLY. Replace with transactions fetched from the
  // database for the current user (newest first, paginated). The timestamps
  // below are relative to "now" just so the demo shows Today / Yesterday.
  late final List<HistoryTransaction> _transactions = _buildDemoData();

  static List<HistoryTransaction> _buildDemoData() {
    final now = DateTime.now();
    DateTime at(int daysAgo, int hour, int minute) =>
        DateTime(now.year, now.month, now.day - daysAgo, hour, minute);

    return [
      HistoryTransaction(
        title: 'Mang Inasal Lunch',
        subtitle: 'Daily Expense',
        amount: -120,
        category: TxCategory.expense,
        dateTime: at(0, 12, 45),
      ),
      HistoryTransaction(
        title: 'Saved to ELYU 2027',
        subtitle: 'Savings Goal',
        amount: 500,
        category: TxCategory.savings,
        dateTime: at(0, 8, 45),
      ),
      HistoryTransaction(
        title: 'Received from Matt Ymballa',
        subtitle: 'Utang (Repayment)',
        amount: 200,
        category: TxCategory.utang,
        dateTime: at(1, 14, 30),
      ),
      HistoryTransaction(
        title: 'Spotify Student',
        subtitle: 'Subscription',
        amount: -149,
        category: TxCategory.subscription,
        dateTime: at(1, 11, 15),
      ),
      HistoryTransaction(
        title: 'Lent to Ludwig Calayo',
        subtitle: 'Utang (Pautang)',
        amount: -300,
        category: TxCategory.utang,
        dateTime: at(3, 15, 15),
      ),
      HistoryTransaction(
        title: 'Repaid Cedrick Eusebio',
        subtitle: 'Utang (Repayment)',
        amount: -300,
        category: TxCategory.utang,
        dateTime: at(3, 13, 0),
      ),
    ];
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // TODO(backend): search + category filtering happen locally on the demo list.
  // With real data, pass `_query` and `_filter` to the API instead.
  List<HistoryTransaction> get _filtered {
    final q = _query.toLowerCase().trim();
    final list = _transactions.where((t) {
      final matchesCategory = _filter == null || t.category == _filter;
      final matchesSearch = q.isEmpty ||
          t.title.toLowerCase().contains(q) ||
          t.subtitle.toLowerCase().contains(q);
      return matchesCategory && matchesSearch;
    }).toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return list;
  }

  /// Groups an already-sorted list by calendar day (order preserved).
  List<MapEntry<DateTime, List<HistoryTransaction>>> _grouped(
      List<HistoryTransaction> list) {
    final groups = <DateTime, List<HistoryTransaction>>{};
    for (final t in list) {
      groups.putIfAbsent(_dayOnly(t.dateTime), () => []).add(t);
    }
    return groups.entries.toList();
  }

  @override
  Widget build(BuildContext context) {
    final groups = _grouped(_filtered);

    return Scaffold(
      backgroundColor: HistoryColors.background,
      body: Column(
        children: [
          const _TopBar(),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: _SearchBar(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _FilterPills(
                      selected: _filter,
                      onChanged: (c) => setState(() => _filter = c),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: groups.isEmpty
                          ? const _EmptyState()
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              children: [
                                for (final g in groups) ...[
                                  _DateGroup(
                                    label: groupLabel(g.key),
                                    items: g.value,
                                  ),
                                  const SizedBox(height: 20),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomNav(
        index: _navIndex,
        // TODO(backend/app): only highlights the tab. Needs real routing to the
        // Home / Spending / Savings / Utang screens.
        onTap: (i) => setState(() => _navIndex = i),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Top bar
// ---------------------------------------------------------------------------
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: HistoryColors.background.withOpacity(0.92),
        border: Border(
          bottom: BorderSide(color: HistoryColors.borderSoft.withOpacity(0.8)),
        ),
        boxShadow: [
          BoxShadow(
            color: HistoryColors.primary.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: HistoryColors.primary,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: HistoryColors.primary.withOpacity(0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.account_balance_wallet,
                      size: 20, color: Colors.white),
                ),
                const SizedBox(width: 10),
                const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('POCKT',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1,
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w900,
                          color: HistoryColors.primary,
                        )),
                    SizedBox(height: 2),
                    Text('Transaction History',
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.2,
                          letterSpacing: -0.2,
                          fontWeight: FontWeight.w600,
                          color: HistoryColors.textDark,
                        )),
                  ],
                ),
                const Spacer(),
                // TODO(backend): notifications button does nothing, and the
                // profile initials ("CB") + unread badge dot below are static.
                // Needs the user profile and unread-notification state.
                IconButton(
                  onPressed: () {},
                  tooltip: 'Notifications',
                  icon: const Icon(Icons.notifications_none,
                      size: 22, color: HistoryColors.textDark),
                ),
                const SizedBox(width: 4),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: HistoryColors.primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: HistoryColors.borderSoft, width: 2),
                      ),
                      child: const Text('CB',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: HistoryColors.primary,
                          )),
                    ),
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: HistoryColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: HistoryColors.background, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Search bar + filter pills
// ---------------------------------------------------------------------------
class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c),
        );

    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: HistoryColors.textDark,
        ),
        decoration: InputDecoration(
          hintText: 'Search transactions or contacts...',
          hintStyle: const TextStyle(
            fontSize: 14,
            color: HistoryColors.textMuted,
          ),
          filled: true,
          fillColor: HistoryColors.primaryLight,
          contentPadding: EdgeInsets.zero,
          prefixIcon: const Icon(Icons.search,
              size: 20, color: HistoryColors.textMuted),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close,
                      size: 18, color: HistoryColors.textMuted),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          enabledBorder: border(HistoryColors.borderSoft),
          focusedBorder: border(HistoryColors.primary),
        ),
      ),
    );
  }
}

class _FilterPills extends StatelessWidget {
  const _FilterPills({required this.selected, required this.onChanged});

  final TxCategory? selected;
  final ValueChanged<TxCategory?> onChanged;

  static const _items = <(TxCategory?, String)>[
    (null, 'All'),
    (TxCategory.expense, 'Expenses'),
    (TxCategory.savings, 'Savings'),
    (TxCategory.utang, 'Utang'),
    (TxCategory.subscription, 'Subscriptions'),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final (category, label) = _items[i];
          final active = category == selected;
          return GestureDetector(
            onTap: () => onChanged(category),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? HistoryColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: active ? Colors.transparent : HistoryColors.borderSoft,
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: HistoryColors.primary.withOpacity(0.25),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : HistoryColors.textDark,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Date group + transaction row
// ---------------------------------------------------------------------------
class _DateGroup extends StatelessWidget {
  const _DateGroup({required this.label, required this.items});

  final String label;
  final List<HistoryTransaction> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(label,
              style: const TextStyle(
                fontSize: 14,
                letterSpacing: -0.2,
                fontWeight: FontWeight.w700,
                color: HistoryColors.textDark,
              )),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          // TODO(backend): rows are not tappable yet. Add a detail view (and
          // edit / delete if allowed) once transactions come from the DB.
          _TransactionTile(tx: items[i]),
        ],
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.tx});

  final HistoryTransaction tx;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HistoryColors.borderSoft),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0D000000), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: HistoryColors.textDark,
                    )),
                Text(tx.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: HistoryColors.textMuted,
                    )),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(signedPeso(tx.amount),
                  style: TextStyle(
                    fontSize: 14,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w700,
                    color: tx.isIncome
                        ? HistoryColors.incomeGreen
                        : HistoryColors.expenseRed,
                  )),
              Text(formatTime(tx.dateTime),
                  style: const TextStyle(
                    fontSize: 11,
                    color: HistoryColors.textMuted,
                  )),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  // TODO(backend): also needs a separate "no transactions yet" state (for a new
  // user) and loading / error states.
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: HistoryColors.primaryLight,
              child: Icon(Icons.history,
                  size: 28, color: HistoryColors.primary),
            ),
            SizedBox(height: 12),
            Text('No transactions found',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: HistoryColors.textDark,
                )),
            SizedBox(height: 4),
            Text('Try a different search or filter.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: HistoryColors.textMuted)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom navigation
// ---------------------------------------------------------------------------
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  static const _items = <(IconData, String)>[
    (Icons.grid_view, 'Home'),
    (Icons.account_balance_wallet, 'Spending'),
    (Icons.savings, 'Savings'),
    (Icons.handshake, 'Utang'),
    (Icons.history, 'History'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        border: const Border(top: BorderSide(color: HistoryColors.borderSoft)),
        boxShadow: [
          BoxShadow(
            color: HistoryColors.primary.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: SizedBox(
              height: 80,
              child: Row(
                children: [
                  for (var i = 0; i < _items.length; i++)
                    Expanded(
                      child: InkWell(
                        onTap: () => onTap(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 48,
                              height: 32,
                              decoration: BoxDecoration(
                                color: i == index
                                    ? HistoryColors.primary.withOpacity(0.1)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Icon(
                                _items[i].$1,
                                size: 22,
                                color: i == index
                                    ? HistoryColors.primary
                                    : HistoryColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _items[i].$2,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: i == index
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: i == index
                                    ? HistoryColors.primary
                                    : HistoryColors.textMuted,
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
      ),
    );
  }
}