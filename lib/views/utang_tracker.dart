import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ===========================================================================
// NOTE FOR BACKEND / INTEGRATION
// ---------------------------------------------------------------------------
// This screen is currently a UI prototype. NONE of it is connected to the
// database yet. All data is hardcoded or held in local widget state and is
// lost on restart. Items that still need proper integration are marked with
// `TODO(backend)` throughout this file:
//
//   1. Utang list          -> load from DB (GET utang records for the
//                             logged-in user: id, person, note, type, original
//                             amount, paid amount, due date, settled_at)
//   2. Add Utang           -> dialog UI done (AddUtangDialog), but the record
//                             is NOT persisted: POST it and use the returned
//                             record (with its real id)
//   3. Record Payment      -> dialog UI done (RecordPaymentDialog), but the
//                             payment is NOT persisted: save it as a payment
//                             transaction + update the record's paid amount
//   4. Settled date        -> set server-side when the balance reaches 0
//   5. Summary cards       -> "Borrowed" / "Lent" totals and active counts are
//                             computed from the local demo list; should come
//                             from the API (or be derived from fetched data)
//   6. Status (Overdue /   -> computed on the device from the due date. Should
//      Pending / Paid)        be computed (or at least verified) server-side
//   7. Person field        -> free text only. The contacts button does nothing;
//                             needs a contact picker or a saved-people list
//   8. Edit / delete       -> NOT in the UI yet. Needs edit form + update call,
//                             and a delete / soft-delete call with confirmation
//   9. Header (profile initials, notification button) and bottom-nav routing
//  10. Loading / error / empty states (only a basic empty state exists)
//  11. Validation: payment must be > 0 and <= remaining balance. These checks
//      are done in the dialogs, but MUST also be enforced server-side
//
// Money values are `double` for the prototype. Consider integer centavos or a
// Decimal type once real data is used.
// ===========================================================================

void main() => runApp(const UtangApp());

// ---------------------------------------------------------------------------
// Colors
// ---------------------------------------------------------------------------
class UtangColors {
  static const royalPurple = Color(0xFF7C3AED);
  static const confirmPurple = Color(0xFF672CE6);
  static const deepPurple = Color(0xFF451D8A);
  static const brightLavender = Color(0xFFA68CF9);
  static const lightLavender = Color(0xFFE1DBFF);
  static const softLavender = Color(0xFFCABEFE);
  static const midnightPurple = Color(0xFF11042A);
  static const mutedPurple = Color(0xFF7B7487);
  static const bodyText = Color(0xFF4A4455);
  static const background = Color(0xFFF8F7FF);
  static const segmentBg = Color(0xFFEDE8FF);
  static const toggleBg = Color(0xFFF0EBFF);
  static const surfaceLow = Color(0xFFF3EFFF);
  static const chipBg = Color(0xFFF4EAFF);
  static const chipText = Color(0xFF664CB4);
  static const error = Color(0xFFBA1A1A);
  static const errorBg = Color(0xFFFFDAD6);
  static const pendingText = Color(0xFF92400E);
  static const pendingIcon = Color(0xFFB45309);
  static const pendingBg = Color(0xFFFEF3C7);
  static const paidText = Color(0xFF065F46);
  static const paidIcon = Color(0xFF10B981);
  static const paidBg = Color(0xFFD1FAE5);
}

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------
enum UtangType { lent, borrowed }

enum UtangStatus { pending, overdue, paid }

class UtangRecord {
  UtangRecord({
    required this.person,
    required this.note,
    required this.type,
    required this.original,
    required this.due,
    this.paid = 0,
    this.settledDate,
  });

  String person;
  String note;
  UtangType type;
  double original;
  double paid;
  DateTime due;
  DateTime? settledDate;

  double get balance => (original - paid).clamp(0, double.infinity).toDouble();
  bool get isSettled => balance <= 0.005;
  double get progress =>
      original <= 0 ? 0 : (paid / original).clamp(0.0, 1.0).toDouble();
  String get initials => utangInitials(person);

  // TODO(backend): status is derived from the device's date. Prefer a
  // server-provided status / overdue flag.
  UtangStatus get status {
    if (isSettled) return UtangStatus.paid;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(due.year, due.month, due.day);
    return d.isBefore(today) ? UtangStatus.overdue : UtangStatus.pending;
  }
}

String _group(String digits) => digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// Always shows centavos, e.g. ₱1,250.00
String utangPeso(num v) {
  final parts = v.toStringAsFixed(2).split('.');
  return '₱${_group(parts[0])}.${parts[1]}';
}

/// Drops centavos when the amount is whole, e.g. ₱300
String utangPesoShort(num v) =>
    v == v.roundToDouble() ? '₱${_group(v.round().toString())}' : utangPeso(v);

String utangDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${months[d.month - 1]} ${d.day.toString().padLeft(2, '0')}, ${d.year}';
}

String utangInitials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

// ---------------------------------------------------------------------------
// App
// ---------------------------------------------------------------------------
class UtangApp extends StatelessWidget {
  const UtangApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POCKT',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: UtangColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: UtangColors.royalPurple),
        // To use Plus Jakarta Sans, add the google_fonts package and set:
        // textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      ),
      home: const UtangTrackerScreen(),
    );
  }
}

// ---------------------------------------------------------------------------
// Utang Tracker screen
// ---------------------------------------------------------------------------
enum UtangFilter { all, borrowed, lent }

class UtangTrackerScreen extends StatefulWidget {
  const UtangTrackerScreen({super.key});

  @override
  State<UtangTrackerScreen> createState() => _UtangTrackerScreenState();
}

class _UtangTrackerScreenState extends State<UtangTrackerScreen> {
  int _navIndex = 3;
  UtangFilter _filter = UtangFilter.all;

  // TODO(backend): DEMO DATA ONLY. Replace with utang records fetched from the
  // database for the current user (include id, person, note, type, original,
  // paid, due date, settled_at). Also add loading / error / empty states.
  // Due dates below are relative to today just so the demo shows each status.
  final List<UtangRecord> _records = [
    UtangRecord(
      person: 'Ludwig Calayo',
      note: 'Thesis Book & Printing',
      type: UtangType.lent,
      original: 500,
      paid: 200,
      due: DateTime.now().subtract(const Duration(days: 4)),
    ),
    UtangRecord(
      person: 'Cedrick Eusebio',
      note: 'Classmate / Barkada',
      type: UtangType.borrowed,
      original: 300,
      due: DateTime.now().add(const Duration(days: 8)),
    ),
    UtangRecord(
      person: 'Matt Ymballa',
      note: 'Milk Tea Treat',
      type: UtangType.lent,
      original: 120,
      paid: 120,
      due: DateTime.now().subtract(const Duration(days: 6)),
      settledDate: DateTime.now().subtract(const Duration(days: 6)),
    ),
  ];

  List<UtangRecord> get _visible => switch (_filter) {
        UtangFilter.all => _records,
        UtangFilter.borrowed =>
          _records.where((r) => r.type == UtangType.borrowed).toList(),
        UtangFilter.lent =>
          _records.where((r) => r.type == UtangType.lent).toList(),
      };

  List<UtangRecord> _active(UtangType t) =>
      _records.where((r) => r.type == t && !r.isSettled).toList();

  // TODO(backend): totals are computed from the local demo list. Use the API's
  // aggregate (or the fetched records) once the data is real.
  double _total(UtangType t) => _active(t).fold(0.0, (s, r) => s + r.balance);

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: UtangColors.midnightPurple,
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 160),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
            side: BorderSide(
                color: UtangColors.royalPurple.withOpacity(0.5)),
          ),
          duration: const Duration(milliseconds: 2500),
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle,
                  size: 18, color: UtangColors.brightLavender),
              const SizedBox(width: 8),
              Flexible(
                child: Text(msg,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _openAddUtang() async {
    final record = await showUtangDialog<UtangRecord>(
        context, const AddUtangDialog());
    if (record == null) return;

    // TODO(backend): NOT SAVED TO DATABASE. POST the new record (type, person,
    // amount, note, due date) for the current user, await the response and use
    // the returned record (with its real id) instead of the locally built one.
    // Handle failures with an error message / rollback.
    setState(() => _records.insert(0, record));
    _toast(record.type == UtangType.lent
        ? 'Utang record added!'
        : 'Inutang record added!');
  }

  Future<void> _openRecordPayment(UtangRecord record) async {
    final result = await showUtangDialog<RecordPaymentResult>(
        context, RecordPaymentDialog(record: record));
    if (result == null) return;

    // TODO(backend): NOT SAVED TO DATABASE. POST this payment (record id,
    // amount, payment date), await the response, and only then update the UI
    // from the server's returned record. The "> 0" and "<= remaining balance"
    // checks done in RecordPaymentDialog must also be enforced server-side.
    // The settled date should be set by the server when the balance hits 0.
    setState(() {
      record.paid += result.amount;
      if (record.isSettled) record.settledDate = result.date;
    });
    _toast('Payment recorded for ${record.person}! 🎉');
  }

  void _openDetails(UtangRecord record) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: UtangColors.midnightPurple.withOpacity(0.6),
      isScrollControlled: true,
      builder: (ctx) => _DetailsSheet(
        record: record,
        onRecordPayment: () {
          Navigator.pop(ctx);
          _openRecordPayment(record);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return Scaffold(
      backgroundColor: UtangColors.background,
      body: Column(
        children: [
          const _TopBar(),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryCard(
                            label: 'Borrowed',
                            amount: _total(UtangType.borrowed),
                            count: _active(UtangType.borrowed).length,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _SummaryCard(
                            label: 'Lent',
                            amount: _total(UtangType.lent),
                            count: _active(UtangType.lent).length,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _FilterTabs(
                      selected: _filter,
                      onChanged: (f) => setState(() => _filter = f),
                    ),
                    const SizedBox(height: 16),
                    if (visible.isEmpty)
                      const _EmptyState()
                    else
                      for (final r in visible) ...[
                        _RecordCard(
                          record: r,
                          onTap: () => _openDetails(r),
                          onRecordPayment: () => _openRecordPayment(r),
                        ),
                        const SizedBox(height: 14),
                      ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AddUtangBar(onPressed: _openAddUtang),
          _BottomNav(
            index: _navIndex,
            // TODO(backend/app): only highlights the tab. Needs real routing to
            // the Home / Spending / Savings / More screens.
            onTap: (i) => setState(() => _navIndex = i),
          ),
        ],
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
        color: UtangColors.background.withOpacity(0.9),
        border: Border(
          bottom: BorderSide(color: UtangColors.lightLavender.withOpacity(0.7)),
        ),
        boxShadow: [
          BoxShadow(
            color: UtangColors.deepPurple.withOpacity(0.05),
            blurRadius: 12,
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
                    borderRadius: BorderRadius.circular(12),
                    gradient: const LinearGradient(
                      begin: Alignment.bottomLeft,
                      end: Alignment.topRight,
                      colors: [UtangColors.deepPurple, UtangColors.royalPurple],
                    ),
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
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w800,
                          color: UtangColors.royalPurple,
                        )),
                    SizedBox(height: 2),
                    Text('Utang Tracker',
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.2,
                          letterSpacing: -0.2,
                          fontWeight: FontWeight.w700,
                          color: UtangColors.midnightPurple,
                        )),
                  ],
                ),
                const Spacer(),
                // TODO(backend): notifications button does nothing and the
                // profile initials ("CB") below are hardcoded. Needs the user
                // profile and unread-notification state from the backend.
                IconButton(
                  onPressed: () {},
                  tooltip: 'Notifications',
                  icon: const Icon(Icons.notifications_none,
                      size: 22, color: UtangColors.deepPurple),
                ),
                const SizedBox(width: 2),
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: UtangColors.royalPurple,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: UtangColors.royalPurple.withOpacity(0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Text('CB',
                      style: TextStyle(
                        fontSize: 13,
                        letterSpacing: 0.4,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      )),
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
// Summary cards + filter tabs
// ---------------------------------------------------------------------------
BoxDecoration _cardDecoration() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: UtangColors.lightLavender.withOpacity(0.8)),
      boxShadow: [
        BoxShadow(
          color: UtangColors.deepPurple.withOpacity(0.06),
          blurRadius: 12,
          offset: const Offset(0, 2),
        ),
      ],
    );

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.amount,
    required this.count,
  });

  final String label;
  final double amount;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: UtangColors.mutedPurple,
              )),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(utangPeso(amount),
                style: const TextStyle(
                  fontSize: 24,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                  color: UtangColors.royalPurple,
                )),
          ),
          const SizedBox(height: 2),
          Text('$count active ${count == 1 ? 'record' : 'records'}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: UtangColors.mutedPurple,
              )),
        ],
      ),
    );
  }
}

class _FilterTabs extends StatelessWidget {
  const _FilterTabs({required this.selected, required this.onChanged});

  final UtangFilter selected;
  final ValueChanged<UtangFilter> onChanged;

  static const _labels = {
    UtangFilter.all: 'All',
    UtangFilter.borrowed: 'Borrowed',
    UtangFilter.lent: 'Lent',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: UtangColors.segmentBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final f in UtangFilter.values)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(f),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: f == selected
                        ? UtangColors.royalPurple
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: f == selected
                        ? [
                            BoxShadow(
                              color: UtangColors.royalPurple.withOpacity(0.25),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    _labels[f]!,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          f == selected ? FontWeight.w600 : FontWeight.w500,
                      color: f == selected
                          ? Colors.white
                          : UtangColors.bodyText,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Record card
// ---------------------------------------------------------------------------
class _Avatar extends StatelessWidget {
  const _Avatar(this.initials, {this.size = 40, this.fontSize = 14});

  final String initials;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: UtangColors.lightLavender,
        shape: BoxShape.circle,
      ),
      child: Text(initials,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: UtangColors.deepPurple,
          )),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.record,
    required this.onTap,
    required this.onRecordPayment,
  });

  final UtangRecord record;
  final VoidCallback onTap;
  final VoidCallback onRecordPayment;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final status = r.status;

    final IconData dueIcon;
    final Color dueColor;
    final Color badgeBg;
    final Color badgeFg;
    final String badgeText;
    final String dueText;

    switch (status) {
      case UtangStatus.overdue:
        dueIcon = Icons.event_busy;
        dueColor = UtangColors.error;
        badgeBg = UtangColors.errorBg;
        badgeFg = UtangColors.error;
        badgeText = 'Overdue';
        dueText = 'Due ${utangDate(r.due)}';
      case UtangStatus.pending:
        dueIcon = Icons.event;
        dueColor = UtangColors.pendingIcon;
        badgeBg = UtangColors.pendingBg;
        badgeFg = UtangColors.pendingText;
        badgeText = 'Pending';
        dueText = 'Due ${utangDate(r.due)}';
      case UtangStatus.paid:
        dueIcon = Icons.check_circle;
        dueColor = UtangColors.paidIcon;
        badgeBg = UtangColors.paidBg;
        badgeFg = UtangColors.paidText;
        badgeText = 'Paid';
        dueText = 'Settled ${utangDate(r.settledDate ?? r.due)}';
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Avatar(r.initials),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(r.person,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: UtangColors.midnightPurple,
                        )),
                  ),
                  Text(utangPeso(r.balance),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: UtangColors.royalPurple,
                      )),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right,
                      size: 18, color: UtangColors.mutedPurple),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(
                      color: UtangColors.chipBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      r.type == UtangType.lent ? 'Lent' : 'Borrowed',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: UtangColors.chipText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(r.note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: UtangColors.mutedPurple,
                        )),
                  ),
                ],
              ),
              if (r.paid > 0) ...[
                const SizedBox(height: 12),
                Text(
                  'Original: ${utangPeso(r.original)} • Paid: ${utangPeso(r.paid)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: UtangColors.mutedPurple,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: UtangColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: UtangColors.lightLavender.withOpacity(0.6)),
                ),
                child: Row(
                  children: [
                    Icon(dueIcon, size: 16, color: dueColor),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(dueText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: dueColor,
                          )),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(badgeText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: badgeFg,
                          )),
                    ),
                  ],
                ),
              ),
              if (status != UtangStatus.paid) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: onRecordPayment,
                    icon: const Icon(Icons.payments, size: 18),
                    label: const Text('Record Payment',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w500)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: UtangColors.royalPurple,
                      foregroundColor: Colors.white,
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: UtangColors.lightLavender,
            child: Icon(Icons.handshake,
                size: 28, color: UtangColors.royalPurple),
          ),
          SizedBox(height: 12),
          Text('No utang records yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: UtangColors.midnightPurple,
              )),
          SizedBox(height: 4),
          Text('Keep track of money borrowed or lent with ease.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: UtangColors.mutedPurple)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sticky "Add Utang" bar + bottom navigation
// ---------------------------------------------------------------------------
class _AddUtangBar extends StatelessWidget {
  const _AddUtangBar({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: UtangColors.background.withOpacity(0.95),
        border: Border(
          top: BorderSide(color: UtangColors.lightLavender.withOpacity(0.6)),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Add Utang',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              style: ElevatedButton.styleFrom(
                backgroundColor: UtangColors.royalPurple,
                foregroundColor: Colors.white,
                elevation: 5,
                shadowColor: UtangColors.royalPurple.withOpacity(0.3),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  static const _items = <(IconData, String)>[
    (Icons.grid_view, 'Home'),
    (Icons.account_balance_wallet, 'Spending'),
    (Icons.savings, 'Savings'),
    (Icons.handshake, 'Utang'),
    (Icons.menu, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: UtangColors.background.withOpacity(0.95),
        border: Border(
          top: BorderSide(color: UtangColors.lightLavender.withOpacity(0.8)),
        ),
        boxShadow: [
          BoxShadow(
            color: UtangColors.deepPurple.withOpacity(0.06),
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
              height: 72,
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
                              height: 30,
                              decoration: BoxDecoration(
                                color: i == index
                                    ? UtangColors.lightLavender
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Icon(
                                _items[i].$1,
                                size: 22,
                                color: i == index
                                    ? UtangColors.royalPurple
                                    : UtangColors.mutedPurple,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _items[i].$2,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: i == index
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: i == index
                                    ? UtangColors.royalPurple
                                    : UtangColors.mutedPurple,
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

// ---------------------------------------------------------------------------
// Details bottom sheet
// ---------------------------------------------------------------------------
class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({required this.record, required this.onRecordPayment});

  final UtangRecord record;
  final VoidCallback onRecordPayment;

  Widget _row(
    String label,
    String value, {
    Color color = UtangColors.midnightPurple,
    FontWeight weight = FontWeight.w600,
    double size = 13,
    bool boldLabel = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: boldLabel ? FontWeight.w600 : FontWeight.w400,
              color: UtangColors.bodyText,
            )),
        const SizedBox(width: 12),
        Flexible(
          child: Text(value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: size,
                fontWeight: weight,
                color: color,
              )),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = record;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 448),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, 28 + MediaQuery.of(context).padding.bottom),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 6,
                decoration: BoxDecoration(
                  color: UtangColors.lightLavender,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('UTANG DETAILS',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                              color: UtangColors.royalPurple,
                            )),
                        Text(r.person,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: UtangColors.midnightPurple,
                            )),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: UtangColors.chipBg,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close,
                          size: 20, color: UtangColors.deepPurple),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // TODO(backend): show the real payment history for this record
              // (list of payments with dates) instead of only the totals.
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: UtangColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: UtangColors.lightLavender),
                ),
                child: Column(
                  children: [
                    _row('Purpose / Note', r.note),
                    const SizedBox(height: 10),
                    _row('Original Amount', utangPeso(r.original),
                        weight: FontWeight.w700),
                    const SizedBox(height: 10),
                    _row('Amount Paid', utangPeso(r.paid),
                        weight: FontWeight.w700, color: UtangColors.paidIcon),
                    const SizedBox(height: 10),
                    Divider(
                        height: 1,
                        color: UtangColors.lightLavender.withOpacity(0.8)),
                    const SizedBox(height: 10),
                    _row('Remaining Balance', utangPeso(r.balance),
                        weight: FontWeight.w800,
                        size: 16,
                        color: UtangColors.royalPurple,
                        boldLabel: true),
                    const SizedBox(height: 10),
                    _row(
                      r.isSettled ? 'Settled Date' : 'Due Date',
                      utangDate(r.isSettled ? (r.settledDate ?? r.due) : r.due),
                    ),
                  ],
                ),
              ),
              if (!r.isSettled) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: onRecordPayment,
                    icon: const Icon(Icons.payments, size: 18),
                    label: const Text('Record Payment',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: UtangColors.royalPurple,
                      foregroundColor: Colors.white,
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared dialog helpers
// ---------------------------------------------------------------------------

/// Shows [dialog] with a custom transition: the backdrop fades in and blurs
/// while the card scales up (with a small overshoot) and slides up.
Future<T?> showUtangDialog<T>(BuildContext context, Widget dialog) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: UtangColors.midnightPurple.withOpacity(0.55),
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (_, __, ___) => dialog,
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final pop = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      final fade = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOut,
        reverseCurve: Curves.easeIn,
      );
      return Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: fade,
              builder: (_, __) => BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 4 * fade.value,
                  sigmaY: 4 * fade.value,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          FadeTransition(
            opacity: fade,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.08),
                end: Offset.zero,
              ).animate(pop),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.88, end: 1.0).animate(pop),
                child: child,
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _DialogShell extends StatelessWidget {
  const _DialogShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: UtangColors.background,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: UtangColors.lightLavender),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 358),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                          fontSize: 18,
                          height: 1.2,
                          letterSpacing: -0.2,
                          fontWeight: FontWeight.w700,
                          color: UtangColors.deepPurple,
                        )),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: UtangColors.lightLavender.withOpacity(0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close,
                          size: 20, color: UtangColors.deepPurple),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 0.8,
            fontWeight: FontWeight.w700,
            color: UtangColors.deepPurple,
          )),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          const Icon(Icons.error, size: 14, color: UtangColors.error),
          const SizedBox(width: 4),
          Flexible(
            child: Text(message,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: UtangColors.error,
                )),
          ),
        ],
      ),
    );
  }
}

/// A white rounded box that wraps a borderless input row.
class _InputBox extends StatelessWidget {
  const _InputBox({
    required this.child,
    this.height = 46,
    this.hasError = false,
    this.color = Colors.white,
  });

  final Widget child;
  final double height;
  final bool hasError;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasError ? UtangColors.error : UtangColors.softLavender,
        ),
      ),
      child: child,
    );
  }
}

InputDecoration _bareInput(String hint, TextStyle hintStyle) => InputDecoration(
      isDense: true,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: EdgeInsets.zero,
      hintText: hint,
      hintStyle: hintStyle,
    );

Future<DateTime?> _pickDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first,
    lastDate: last,
    builder: (context, child) => Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: UtangColors.royalPurple,
              onPrimary: Colors.white,
              surface: Colors.white,
            ),
      ),
      child: child!,
    ),
  );
}

// ---------------------------------------------------------------------------
// Pop-up: Add Utang
// ---------------------------------------------------------------------------
class AddUtangDialog extends StatefulWidget {
  const AddUtangDialog({super.key});

  @override
  State<AddUtangDialog> createState() => _AddUtangDialogState();
}

class _AddUtangDialogState extends State<AddUtangDialog> {
  final _amountCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  UtangType _type = UtangType.lent;
  DateTime _due = DateTime.now().add(const Duration(days: 7));
  bool _amountError = false;
  bool _nameError = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _changeDate() async {
    final now = DateTime.now();
    final picked = await _pickDate(
      context,
      initial: _due,
      first: DateTime(now.year, now.month, now.day),
      last: DateTime(now.year + 5),
    );
    if (picked != null) setState(() => _due = picked);
  }

  void _submit() {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final name = _nameCtrl.text.trim();

    setState(() {
      _amountError = amount <= 0;
      _nameError = name.isEmpty;
    });
    if (_amountError || _nameError) {
      HapticFeedback.mediumImpact();
      return;
    }

    final desc = _descCtrl.text.trim();
    Navigator.pop(
      context,
      UtangRecord(
        person: name,
        note: desc.isEmpty ? 'No description' : desc,
        type: _type,
        original: amount,
        due: _due,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const hintStyle = TextStyle(color: UtangColors.mutedPurple);

    return _DialogShell(
      title: 'Add Utang',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Transaction type toggle
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: UtangColors.toggleBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: UtangColors.lightLavender.withOpacity(0.8)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _TypeToggle(
                    icon: Icons.arrow_outward,
                    title: 'Pina-utang',
                    subtitle: 'Sisingilin (I Lent)',
                    selected: _type == UtangType.lent,
                    onTap: () => setState(() => _type = UtangType.lent),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _TypeToggle(
                    icon: Icons.call_received,
                    title: 'Inutang',
                    subtitle: 'Babayaran (I Borrowed)',
                    selected: _type == UtangType.borrowed,
                    onTap: () => setState(() => _type = UtangType.borrowed),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Amount
          const _FieldLabel('Amount'),
          _InputBox(
            hasError: _amountError,
            child: Row(
              children: [
                const Text('₱',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: UtangColors.deepPurple,
                    )),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    onChanged: (_) {
                      if (_amountError) setState(() => _amountError = false);
                    },
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: UtangColors.deepPurple,
                    ),
                    decoration: _bareInput(
                      '0.00',
                      hintStyle.copyWith(
                          fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_amountError) const _ErrorText('Amount must be greater than ₱0'),
          const SizedBox(height: 12),

          // 3. Person
          const _FieldLabel('Kanino / Blockmate (Person)'),
          _InputBox(
            hasError: _nameError,
            child: Row(
              children: [
                const Icon(Icons.person,
                    size: 18, color: UtangColors.royalPurple),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) {
                      if (_nameError) setState(() => _nameError = false);
                    },
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: UtangColors.midnightPurple,
                    ),
                    decoration: _bareInput(
                      'e.g. Ludwig Calayo',
                      hintStyle.copyWith(
                          fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
                // TODO(backend): contact picker is NOT implemented. Hook up a
                // contacts plugin (or a saved-people list from the DB) here.
                InkWell(
                  onTap: () {},
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.contacts,
                        size: 20, color: UtangColors.chipText),
                  ),
                ),
              ],
            ),
          ),
          if (_nameError) const _ErrorText('Person name is required'),
          const SizedBox(height: 12),

          // 4. Description
          const _FieldLabel('Details / Description'),
          _InputBox(
            child: TextField(
              controller: _descCtrl,
              style: const TextStyle(
                  fontSize: 13, color: UtangColors.midnightPurple),
              decoration: _bareInput(
                'e.g. Group project print / Lunch',
                hintStyle.copyWith(fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 5. Due date
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: UtangColors.lightLavender),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _FieldLabel('Kailan Babayaran? (Target Due Date)'),
                const SizedBox(height: 2),
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: UtangColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: UtangColors.softLavender),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today,
                          size: 18, color: UtangColors.royalPurple),
                      const SizedBox(width: 10),
                      const Text('Due:',
                          style: TextStyle(
                              fontSize: 12, color: UtangColors.bodyText)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(utangDate(_due),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: UtangColors.midnightPurple,
                            )),
                      ),
                      GestureDetector(
                        onTap: _changeDate,
                        child: const Text('Change',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: UtangColors.royalPurple,
                            )),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 6. Actions
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check_circle, size: 18),
              label: Text(
                _type == UtangType.lent
                    ? 'Save Utang Record'
                    : 'Save Inutang Record',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: UtangColors.royalPurple,
                foregroundColor: Colors.white,
                elevation: 3,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: UtangColors.bodyText,
              padding: const EdgeInsets.symmetric(vertical: 6),
            ),
            child: const Text('Cancel',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

class _TypeToggle extends StatelessWidget {
  const _TypeToggle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? UtangColors.royalPurple : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: UtangColors.royalPurple.withOpacity(0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 16,
                    color: selected ? Colors.white : UtangColors.deepPurple),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color:
                            selected ? Colors.white : UtangColors.deepPurple,
                      )),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: selected
                      ? Colors.white.withOpacity(0.9)
                      : UtangColors.bodyText,
                )),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pop-up: Record Payment
// ---------------------------------------------------------------------------
class RecordPaymentResult {
  const RecordPaymentResult({required this.amount, required this.date});

  final double amount;
  final DateTime date;
}

enum _PayCheck { invalid, exceeds, partial, full }

class RecordPaymentDialog extends StatefulWidget {
  const RecordPaymentDialog({super.key, required this.record});

  final UtangRecord record;

  @override
  State<RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<RecordPaymentDialog> {
  late final TextEditingController _amountCtrl;
  DateTime _date = DateTime.now();

  UtangRecord get r => widget.record;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(text: r.balance.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  double? get _amount => double.tryParse(_amountCtrl.text.trim());

  _PayCheck get _check {
    final a = _amount;
    if (a == null || a <= 0) return _PayCheck.invalid;
    if (a > r.balance + 0.005) return _PayCheck.exceeds;
    if ((a - r.balance).abs() <= 0.005) return _PayCheck.full;
    return _PayCheck.partial;
  }

  double get _remainingAfter {
    final a = _amount ?? 0;
    if (_check == _PayCheck.exceeds) return r.balance;
    return (r.balance - a).clamp(0, double.infinity).toDouble();
  }

  Future<void> _changeDate() async {
    final now = DateTime.now();
    final picked = await _pickDate(
      context,
      initial: _date,
      first: DateTime(now.year - 2),
      last: DateTime(now.year, now.month, now.day),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    final check = _check;
    if (check == _PayCheck.invalid || check == _PayCheck.exceeds) {
      HapticFeedback.mediumImpact();
      return;
    }
    Navigator.pop(
      context,
      RecordPaymentResult(amount: _amount!, date: _date),
    );
  }

  @override
  Widget build(BuildContext context) {
    final check = _check;
    final hasError = check == _PayCheck.invalid || check == _PayCheck.exceeds;
    final enabled = !hasError;
    final isLent = r.type == UtangType.lent;

    return _DialogShell(
      title: 'Record Payment',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Debt summary card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _cardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Avatar(r.initials, size: 36, fontSize: 12),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.person,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: UtangColors.midnightPurple,
                              )),
                          const SizedBox(height: 2),
                          Text(
                            isLent
                                ? 'Pautang (You Lent) • ${r.note}'
                                : 'Inutang (You Borrowed) • ${r.note}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: UtangColors.bodyText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (r.status == UtangStatus.overdue) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.error,
                                size: 12, color: UtangColors.error),
                            SizedBox(width: 4),
                            Text('Overdue',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: UtangColors.error,
                                )),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: UtangColors.surfaceLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: UtangColors.lightLavender.withOpacity(0.4)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                          child: _Metric('Original', utangPeso(r.original),
                              UtangColors.midnightPurple)),
                      Expanded(
                          child: _Metric('Remaining', utangPeso(r.balance),
                              UtangColors.deepPurple)),
                      Expanded(
                          child: _Metric('Due Date', utangDate(r.due),
                              UtangColors.midnightPurple)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: r.progress),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOut,
                    builder: (_, value, __) => LinearProgressIndicator(
                      value: value,
                      minHeight: 6,
                      backgroundColor:
                          UtangColors.lightLavender.withOpacity(0.6),
                      valueColor: const AlwaysStoppedAnimation(
                          UtangColors.royalPurple),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle,
                              size: 12, color: UtangColors.royalPurple),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${utangPesoShort(r.paid)} paid of ${utangPesoShort(r.original)}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: UtangColors.royalPurple,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('${utangPesoShort(r.balance)} remaining',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: UtangColors.bodyText,
                        )),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Payment amount
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _cardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Text('PAYMENT AMOUNT',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w700,
                            color: UtangColors.bodyText,
                          )),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => setState(() {
                        _amountCtrl.text = r.balance.toStringAsFixed(2);
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: UtangColors.surfaceLow,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color: UtangColors.softLavender.withOpacity(0.8)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check,
                                size: 12, color: UtangColors.royalPurple),
                            const SizedBox(width: 4),
                            Text('Pay in full (${utangPesoShort(r.balance)})',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: UtangColors.royalPurple,
                                )),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _InputBox(
                  height: 48,
                  color: UtangColors.background,
                  hasError: hasError,
                  child: Row(
                    children: [
                      const Text('₱',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: UtangColors.royalPurple,
                          )),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.]')),
                          ],
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(
                            fontSize: 20,
                            letterSpacing: -0.2,
                            fontWeight: FontWeight.w800,
                            color: UtangColors.midnightPurple,
                          ),
                          decoration: _bareInput(
                            '0.00',
                            const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: UtangColors.mutedPurple,
                            ),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: UtangColors.lightLavender,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('PHP Peso',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: UtangColors.deepPurple,
                            )),
                      ),
                    ],
                  ),
                ),
                if (check == _PayCheck.invalid)
                  const _ErrorText('Amount must be greater than ₱0'),
                if (check == _PayCheck.exceeds)
                  _ErrorText(
                      'Amount cannot exceed the remaining balance of ${utangPeso(r.balance)}'),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3. Payment date
          Container(
            padding: const EdgeInsets.all(12),
            decoration: _cardDecoration(),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: UtangColors.surfaceLow,
                    shape: BoxShape.circle,
                    border: Border.all(color: UtangColors.lightLavender),
                  ),
                  child: const Icon(Icons.calendar_today,
                      size: 16, color: UtangColors.royalPurple),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Payment Date',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1,
                            fontWeight: FontWeight.w500,
                            color: UtangColors.bodyText,
                          )),
                      const SizedBox(height: 3),
                      Text(
                        _sameDay(_date, DateTime.now())
                            ? 'Today, ${utangDate(_date)}'
                            : utangDate(_date),
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: UtangColors.midnightPurple,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: _changeDate,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: UtangColors.segmentBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.calendar_month,
                        size: 16, color: UtangColors.deepPurple),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4. Remaining balance preview
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: UtangColors.surfaceLow,
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: UtangColors.softLavender.withOpacity(0.8)),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: UtangColors.lightLavender,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.account_balance_wallet,
                      size: 16, color: UtangColors.deepPurple),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Remaining balance:',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: UtangColors.bodyText,
                          )),
                      Text(utangPeso(_remainingAfter),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: UtangColors.deepPurple,
                          )),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(scale: anim, child: child),
                  ),
                  child: check == _PayCheck.full
                      ? Container(
                          key: const ValueKey('paid'),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: UtangColors.confirmPurple,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check, size: 12, color: Colors.white),
                              SizedBox(width: 4),
                              Text('Marked as Paid ✓',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  )),
                            ],
                          ),
                        )
                      : const SizedBox(key: ValueKey('none')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 5. Actions
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: enabled ? _submit : null,
              icon: const Icon(Icons.check_circle, size: 18),
              label: const Text('Confirm & Record Payment',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                backgroundColor: UtangColors.confirmPurple,
                foregroundColor: Colors.white,
                disabledBackgroundColor: UtangColors.softLavender,
                disabledForegroundColor: Colors.white,
                elevation: enabled ? 3 : 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: UtangColors.bodyText,
              padding: const EdgeInsets.symmetric(vertical: 6),
            ),
            child: const Text('Cancel',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.valueColor);

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w500,
              color: UtangColors.bodyText,
            )),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: valueColor,
              )),
        ),
      ],
    );
  }
}