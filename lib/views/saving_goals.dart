import 'dart:math' as math;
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
//   1. Goals list          -> load from DB (GET goals for the logged-in user)
//   2. Add Savings         -> dialog UI done (ContributionDialog), but the deposit
//                             is NOT persisted: save it as a transaction + update goal
//   3. Delete goal         -> delete / soft-delete in DB (confirm dialog too)
//   4. Edit goal           -> not implemented (UI only)
//   5. New goal            -> dialog UI done (NewGoalDialog), but NOT saved to DB
//   6. Hero totals         -> should come from the API (or be derived from
//                             the fetched goals), not computed from the demo list
//   7. "+₱1,250 this week" -> hardcoded string; needs a weekly-deposits query
//   8. Days left / urgent  -> hardcoded; compute from the real target date
//   9a. Goal category      -> demo-only label (SavingsGoal.category); store it in DB
//   9. Completed date      -> set server-side when the goal reaches its target
//  10. Header (profile, notification badge) and bottom-nav routing
//  11. Loading / error / empty states (none exist yet)
//  12. Validation: deposit amount must be > 0 and checked server-side too
//
// Money values are `double` for the prototype. Consider integer centavos or a
// Decimal type once real data is used.
// ===========================================================================

void main() => runApp(const PocktApp());

// ---------------------------------------------------------------------------
// Colors (from the Tailwind config)
// ---------------------------------------------------------------------------
class AppColors {
  static const royalPurple = Color(0xFF7C3AED);
  static const deepPurple = Color(0xFF451D8A);
  static const brightLavender = Color(0xFFA68CF9);
  static const lightLavender = Color(0xFFE1DBFF);
  static const softLavender = Color(0xFFCABEFE);
  static const midnightPurple = Color(0xFF11042A);
  static const mutedPurple = Color(0xFF5F5575);
  static const background = Color(0xFFF8F7FF);
  static const lavenderBorder = Color(0xFFE4DAFF);
  static const surfaceLow = Color(0xFFF5EEFF);
  static const surfaceContainer = Color(0xFFF2EAFF);
  static const error = Color(0xFFBA1A1A);
}

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------
class SavingsGoal {
  SavingsGoal({
    required this.name,
    required this.icon,
    required this.saved,
    required this.target,
    required this.targetDate,
    this.daysLeft,
    this.urgent = false,
    this.completedOn,
    this.category,
    this.barColor = AppColors.royalPurple,
  });

  String name;
  IconData icon;
  double saved;
  double target;
  String targetDate;
  int? daysLeft;
  bool urgent;
  String? completedOn;
  String? category; // small label shown in the contribution dialog
  Color barColor;

  bool get completed => saved >= target;
  double get progress => (saved / target).clamp(0.0, 1.0);
  int get percent => (progress * 100).round();
  double get remaining => (target - saved).clamp(0, double.infinity);
}

String peso(num v) =>
    '₱${v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';

/// Like [peso] but keeps centavos when the amount isn't a whole number.
String pesoExact(num v) {
  if (v == v.roundToDouble()) return peso(v);
  final parts = v.toStringAsFixed(2).split('.');
  final whole = parts[0]
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '₱$whole.${parts[1]}';
}

String formatDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

// ---------------------------------------------------------------------------
// App
// ---------------------------------------------------------------------------
class PocktApp extends StatelessWidget {
  const PocktApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POCKT',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.royalPurple),
        // To use Plus Jakarta Sans, add the google_fonts package and set:
        // textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      ),
      home: const SavingsScreen(),
    );
  }
}

// ---------------------------------------------------------------------------
// Savings screen
// ---------------------------------------------------------------------------
class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key});

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  int _navIndex = 2;

  // TODO(backend): DEMO DATA ONLY. Replace with goals fetched from the database
  // for the current user (include id, name, icon key, saved, target, target
  // date, completed_at). Also add loading / error / empty states.
  // `daysLeft`, `urgent` and `completedOn` below are hardcoded and should be
  // derived from the real target date / completion timestamp.
  final List<SavingsGoal> _goals = [
    SavingsGoal(
      name: 'ELYU 2027',
      category: 'Barkada & Trip',
      icon: Icons.beach_access,
      saved: 9500,
      target: 15000,
      targetDate: 'Dec 15, 2024',
      daysLeft: 52,
    ),
    SavingsGoal(
      name: 'Concert Ticket w/ Barkada',
      category: 'Events & Life',
      icon: Icons.confirmation_number,
      saved: 3250,
      target: 4500,
      targetDate: 'Nov 20, 2024',
      daysLeft: 27,
      urgent: true,
      barColor: AppColors.brightLavender,
    ),
    SavingsGoal(
      name: 'Emergency Fund',
      category: 'Safety Net',
      icon: Icons.medical_services,
      saved: 1000,
      target: 5000,
      targetDate: 'Dec 31, 2024',
    ),
    SavingsGoal(
      name: 'Thesis Laptop Fund',
      icon: Icons.laptop_chromebook,
      saved: 28000,
      target: 28000,
      targetDate: 'Reached!',
      completedOn: 'Oct 14, 2024',
    ),
  ];

  List<SavingsGoal> get _active => _goals.where((g) => !g.completed).toList();

  // TODO(backend): totals are computed from the local demo list. Use the API's
  // aggregate (or the fetched goals) once the data is real.
  double get _totalSaved => _active.fold(0, (s, g) => s + g.saved);
  double get _totalTarget => _active.fold(0, (s, g) => s + g.target);

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.deepPurple,
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 100),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
            side: BorderSide(
                color: AppColors.brightLavender.withOpacity(0.3)),
          ),
          duration: const Duration(milliseconds: 2500),
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle,
                  size: 18, color: AppColors.brightLavender),
              const SizedBox(width: 8),
              Flexible(
                child: Text(msg,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _openDeposit(SavingsGoal initial) async {
    final result = await showContributionDialog(
      context,
      goals: _active,
      initial: initial,
    );
    if (result == null || result.amount <= 0) return;

    final goal = result.goal; // the user may have switched goals in the dialog
    final amount = result.amount;

    // TODO(backend): NOT SAVED TO DATABASE. Call the API to record this
    // contribution (goal id, amount, timestamp), await the response, and only
    // then update the UI from the server's returned goal. Handle failures with
    // an error message / rollback. The "exceeds remaining target" and
    // completion checks done in ContributionDialog must also be enforced
    // server-side.
    setState(() {
      goal.saved += amount;
      if (goal.completed && goal.completedOn == null) {
        goal.targetDate = 'Reached!';
        goal.completedOn = 'Today';
        goal.daysLeft = null;
        goal.urgent = false;
      }
    });
    _toast('Contribution added! 🎉 ${pesoExact(amount)} credited to '
        '${goal.name} pot.');
  }

  Future<void> _openNewGoal() async {
    final data = await showNewGoalDialog(context);
    if (data == null) return;

    final now = DateTime.now();
    final days = DateTime(data.deadline.year, data.deadline.month,
            data.deadline.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;

    // TODO(backend): NOT SAVED TO DATABASE. POST the new goal (name, target
    // amount, deadline) for the current user and use the returned record
    // (with its real id) instead of building the goal locally. The icon is a
    // fixed default for now; add an icon/category picker if the DB stores one.
    final goal = SavingsGoal(
      name: data.name,
      icon: Icons.savings,
      saved: 0,
      target: data.target,
      targetDate: formatDate(data.deadline),
      daysLeft: days,
      urgent: days <= 30,
    );

    setState(() {
      // Keep completed goals at the bottom of the list.
      final idx = _goals.indexWhere((g) => g.completed);
      _goals.insert(idx == -1 ? _goals.length : idx, goal);
    });
    _toast('Goal "${goal.name}" created!');
  }

  void _deleteGoal(SavingsGoal goal) {
    // TODO(backend): only removes the goal from local state. Needs a DELETE
    // (or soft-delete) call to the database, plus a confirmation dialog.
    setState(() => _goals.remove(goal));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const _TopBar(),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _greetingRow(),
                    const SizedBox(height: 16),
                    _HeroCard(
                      saved: _totalSaved,
                      target: _totalTarget,
                      activeCount: _active.length,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Your Dream Stashes',
                      style: TextStyle(
                        fontSize: 18,
                        height: 24 / 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.deepPurple,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final g in _goals) ...[
                      GoalCard(
                        goal: g,
                        onAdd: () => _openDeposit(g),
                        onDelete: () => _deleteGoal(g),
                        // TODO(backend): Edit goal is a placeholder. Needs an edit
                        // form + update call to the database.
                        onEdit: () => _toast('Edit wizard opens here!'),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _openNewGoal,
                        icon: const Icon(Icons.add_task, size: 20),
                        label: const Text('Add New Savings Goal',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.royalPurple,
                          foregroundColor: Colors.white,
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                        ),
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
        // Home / Spending / Utang / More screens.
        onTap: (i) => setState(() => _navIndex = i),
      ),
    );
  }

  Widget _greetingRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'IPON & TARGETS',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.4,
                fontWeight: FontWeight.w700,
                color: AppColors.royalPurple,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Savings Goals',
              style: TextStyle(
                fontSize: 22,
                height: 28 / 22,
                fontWeight: FontWeight.w700,
                color: AppColors.deepPurple,
              ),
            ),
          ],
        ),
        ElevatedButton.icon(
          onPressed: _openNewGoal,
          icon: const Icon(Icons.add, size: 16),
          label: const Text('New Goal',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.royalPurple,
            foregroundColor: Colors.white,
            elevation: 1,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: const StadiumBorder(),
          ),
        ),
      ],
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
        color: AppColors.background.withOpacity(0.9),
        border: Border(
          bottom: BorderSide(color: AppColors.lavenderBorder.withOpacity(0.6)),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepPurple.withOpacity(0.04),
            blurRadius: 8,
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
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.royalPurple,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.account_balance_wallet,
                      size: 20, color: Colors.white),
                ),
                const SizedBox(width: 8),
                const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('POCKT',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w600,
                          color: AppColors.royalPurple,
                        )),
                    SizedBox(height: 2),
                    Text('Dashboard',
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepPurple,
                        )),
                  ],
                ),
                const Spacer(),
                // TODO(backend): notifications button does nothing, and the
                // profile avatar + unread badge dot below are static. Needs the
                // user profile and unread-notification state from the backend.
                IconButton(
                  onPressed: () {},
                  tooltip: 'Notifications',
                  icon: const Icon(Icons.notifications_none,
                      size: 22, color: AppColors.deepPurple),
                ),
                const SizedBox(width: 4),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: AppColors.softLavender,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person,
                          size: 20, color: AppColors.deepPurple),
                    ),
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.royalPurple,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: AppColors.background, width: 2),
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
// Hero card
// ---------------------------------------------------------------------------
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.saved,
    required this.target,
    required this.activeCount,
  });

  final double saved;
  final double target;
  final int activeCount;

  @override
  Widget build(BuildContext context) {
    final progress = target == 0 ? 0.0 : (saved / target).clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.deepPurple,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.deepPurple.withOpacity(0.4)),
          boxShadow: const [
            BoxShadow(
                color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 6)),
          ],
        ),
        child: Stack(
          children: [
            // Decorative glows (radial gradients that fade out to transparent)
            Positioned(
              right: -40,
              bottom: -48,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.royalPurple.withOpacity(0.75),
                      AppColors.royalPurple.withOpacity(0.35),
                      AppColors.royalPurple.withOpacity(0.0),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              left: -32,
              top: -32,
              child: Container(
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.brightLavender.withOpacity(0.45),
                      AppColors.brightLavender.withOpacity(0.18),
                      AppColors.brightLavender.withOpacity(0.0),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withOpacity(0.15),
                            ),
                            child: const Icon(Icons.savings,
                                size: 18, color: AppColors.brightLavender),
                          ),
                          const SizedBox(width: 8),
                          const Text('Total Ipon Accumulated',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.lightLavender,
                              )),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text('$activeCount Active Goals',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.lightLavender,
                            )),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                              text: peso(saved),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                color: Colors.white,
                              ),
                            ),
                            TextSpan(
                              text: '  of ${peso(target)} target',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.lightLavender
                                    .withOpacity(0.9),
                              ),
                            ),
                          ]),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${(progress * 100).toStringAsFixed(1)}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.brightLavender,
                              )),
                          Text('overall',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.lightLavender
                                    .withOpacity(0.8),
                              )),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: Colors.white.withOpacity(0.2),
                      valueColor: const AlwaysStoppedAnimation(
                          AppColors.brightLavender),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // TODO(backend): "+₱1,250 this week" is HARDCODED. Replace
                      // with the sum of this week's deposits from the database.
                      const Row(
                        children: [
                          Icon(Icons.trending_up,
                              size: 14, color: AppColors.brightLavender),
                          SizedBox(width: 4),
                          Text('+₱1,250 this week',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.lightLavender,
                              )),
                        ],
                      ),
                      Text('${peso(target - saved)} to hit all targets',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.lightLavender.withOpacity(0.8),
                          )),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Goal card
// ---------------------------------------------------------------------------
class GoalCard extends StatelessWidget {
  const GoalCard({
    super.key,
    required this.goal,
    required this.onAdd,
    required this.onDelete,
    required this.onEdit,
  });

  final SavingsGoal goal;
  final VoidCallback onAdd;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final done = goal.completed;

    String subtitle;
    Color subtitleColor = AppColors.mutedPurple;
    FontWeight subtitleWeight = FontWeight.w600;

    if (done) {
      subtitle = 'Completed on ${goal.completedOn}';
    } else if (goal.daysLeft != null) {
      subtitle =
          '${goal.daysLeft} days left${goal.urgent ? '!' : ''}';
      if (goal.urgent) subtitleColor = AppColors.error;
    } else {
      subtitle = 'Target: ${goal.targetDate}';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.lavenderBorder),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F000000), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        children: [
          // Header row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.lightLavender,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(goal.icon, size: 24, color: AppColors.deepPurple),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            goal.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 24 / 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.midnightPurple,
                            ),
                          ),
                        ),
                        if (done) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.lightLavender,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle,
                                    size: 14, color: AppColors.deepPurple),
                                SizedBox(width: 4),
                                Text('Completed',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.deepPurple,
                                    )),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: subtitleWeight,
                          color: subtitleColor,
                        )),
                  ],
                ),
              ),
              if (!done)
                _SmallIconButton(
                    icon: Icons.edit_outlined,
                    tooltip: 'Edit Goal',
                    onTap: onEdit),
              _SmallIconButton(
                  icon: Icons.delete_outline,
                  tooltip: 'Delete Goal',
                  onTap: onDelete),
            ],
          ),
          const SizedBox(height: 12),

          // Progress panel
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceLow,
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: AppColors.lavenderBorder.withOpacity(0.5)),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(
                        text: peso(goal.saved),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepPurple,
                        ),
                      ),
                      TextSpan(
                        text: ' / ${peso(goal.target)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.mutedPurple,
                        ),
                      ),
                    ])),
                    Text('${goal.percent}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: (goal.percent >= 50 && !done)
                              ? AppColors.royalPurple
                              : AppColors.deepPurple,
                        )),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: goal.progress),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOut,
                    builder: (_, value, __) => LinearProgressIndicator(
                      value: value,
                      minHeight: 10,
                      backgroundColor: AppColors.lightLavender,
                      valueColor: AlwaysStoppedAnimation(goal.barColor),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Target: ${goal.targetDate}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mutedPurple,
                        )),
                    Text('${peso(goal.remaining)} remaining',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                          color: AppColors.deepPurple,
                        )),
                  ],
                ),
              ],
            ),
          ),

          // Add savings button (hidden when completed)
          if (!done) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: ElevatedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_circle_outline, size: 16),
                label: const Text('Add Savings',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.royalPurple,
                  foregroundColor: Colors.white,
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SmallIconButton extends StatelessWidget {
  const _SmallIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, size: 18, color: AppColors.mutedPurple),
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      padding: EdgeInsets.zero,
      splashRadius: 18,
    );
  }
}

// ---------------------------------------------------------------------------
// Add Savings Contribution dialog
// ---------------------------------------------------------------------------
class ContributionResult {
  const ContributionResult({required this.goal, required this.amount});

  final SavingsGoal goal;
  final double amount;
}

Future<ContributionResult?> showContributionDialog(
  BuildContext context, {
  required List<SavingsGoal> goals,
  required SavingsGoal initial,
}) {
  return showAnimatedDialog<ContributionResult>(
    context,
    ContributionDialog(goals: goals, initial: initial),
  );
}

enum _ContribCheck { invalid, exceeds, completes, ok }

class ContributionDialog extends StatefulWidget {
  const ContributionDialog({
    super.key,
    required this.goals,
    required this.initial,
  });

  /// Goals the user can switch between (active goals only).
  final List<SavingsGoal> goals;
  final SavingsGoal initial;

  @override
  State<ContributionDialog> createState() => _ContributionDialogState();
}

class _ContributionDialogState extends State<ContributionDialog>
    with SingleTickerProviderStateMixin {
  late SavingsGoal _goal;
  late final TextEditingController _amountCtrl;
  bool _showOptions = false;

  // Staggered entrance: summary card, amount card, buttons.
  late final AnimationController _enter;
  late final List<Animation<double>> _items;

  @override
  void initState() {
    super.initState();
    _goal = widget.initial;

    final start = math.min(500.0, _goal.remaining);
    _amountCtrl = TextEditingController(
      text: start == start.roundToDouble()
          ? start.toStringAsFixed(0)
          : start.toStringAsFixed(2),
    );

    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    _items = List.generate(3, (i) {
      final begin = 0.1 + i * 0.18;
      final end = (begin + 0.5).clamp(0.0, 1.0).toDouble();
      return CurvedAnimation(
        parent: _enter,
        curve: Interval(begin, end, curve: Curves.easeOutCubic),
      );
    });
  }

  @override
  void dispose() {
    _enter.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Widget _stagger(int i, Widget child) {
    return FadeTransition(
      opacity: _items[i],
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.15),
          end: Offset.zero,
        ).animate(_items[i]),
        child: child,
      ),
    );
  }

  // ---- validation ---------------------------------------------------------
  double? get _deposit => double.tryParse(_amountCtrl.text.trim());

  _ContribCheck get _check {
    final d = _deposit;
    final remaining = _goal.remaining;
    if (d == null || d <= 0) return _ContribCheck.invalid;
    if (d > remaining + 0.005) return _ContribCheck.exceeds;
    if ((d - remaining).abs() <= 0.005) return _ContribCheck.completes;
    return _ContribCheck.ok;
  }

  void _submit() {
    final check = _check;
    if (check == _ContribCheck.invalid || check == _ContribCheck.exceeds) {
      return;
    }
    Navigator.pop(
      context,
      ContributionResult(goal: _goal, amount: _deposit!),
    );
  }

  // ---- UI pieces ----------------------------------------------------------
  static const _red = AppColors.error;

  Widget _errorRow(String message) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error, size: 16, color: _red),
        const SizedBox(width: 6),
        Expanded(
          child: Text(message,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _red,
              )),
        ),
      ],
    );
  }

  Widget _successBox() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.lightLavender.withOpacity(0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.softLavender),
      ),
      child: Row(
        children: [
          const Text('🎉', style: TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "Goal completed! You'll reach 100% of your "
              '${pesoExact(_goal.target)} target!',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.deepPurple,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Validation / success message that expands, collapses and cross-fades.
  Widget _feedback(_ContribCheck check) {
    final Widget? content = switch (check) {
      _ContribCheck.invalid => _errorRow('Amount must be greater than ₱0'),
      _ContribCheck.exceeds => _errorRow(
          'Amount cannot exceed the remaining target of '
          '${pesoExact(_goal.remaining)}'),
      _ContribCheck.completes => _successBox(),
      _ContribCheck.ok => null,
    };

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: content == null
            ? const SizedBox(key: ValueKey('none'), width: double.infinity)
            : Padding(
                key: ValueKey(check),
                padding: const EdgeInsets.only(top: 10),
                child: content,
              ),
      ),
    );
  }

  Widget _optionRow(SavingsGoal g) {
    final selected = identical(g, _goal);
    return InkWell(
      onTap: () => setState(() {
        _goal = g;
        _showOptions = false;
      }),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.softLavender : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Icon(g.icon,
                size: 16,
                color:
                    selected ? AppColors.royalPurple : AppColors.mutedPurple),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                g.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color:
                      selected ? AppColors.deepPurple : AppColors.mutedPurple,
                ),
              ),
            ),
            Text('${g.percent}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color:
                      selected ? AppColors.royalPurple : AppColors.mutedPurple,
                )),
          ],
        ),
      ),
    );
  }

  Widget _optionsDrawer() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: !_showOptions
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3EFFD),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.lightLavender),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(4, 0, 4, 6),
                      child: Text('Select Target Goal:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF63587A),
                          )),
                    ),
                    for (final g in widget.goals) ...[
                      _optionRow(g),
                      const SizedBox(height: 4),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _summaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightLavender),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F000000), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.lightLavender,
                  shape: BoxShape.circle,
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: anim, child: child),
                  child: Icon(_goal.icon,
                      key: ValueKey(_goal.icon),
                      size: 20,
                      color: AppColors.deepPurple),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        _goal.name,
                        key: ValueKey(_goal.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: AppColors.midnightPurple,
                        ),
                      ),
                    ),
                    if (_goal.category != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          _goal.category!.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10,
                            letterSpacing: 0.6,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF63587A),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => setState(() => _showOptions = !_showOptions),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3EFFD),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.lightLavender),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Change',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.deepPurple,
                          )),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: _showOptions ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: const Icon(Icons.expand_more,
                            size: 14, color: AppColors.deepPurple),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _optionsDrawer(),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _goal.progress),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              builder: (_, value, __) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                backgroundColor: AppColors.lightLavender,
                valueColor:
                    const AlwaysStoppedAnimation(AppColors.royalPurple),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: pesoExact(_goal.saved),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.midnightPurple,
                      ),
                    ),
                    TextSpan(
                      text: ' of ${pesoExact(_goal.target)} target',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF63587A),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              Text('${pesoExact(_goal.remaining)} remaining',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.royalPurple,
                  )),
            ],
          ),
        ],
      ),
    );
  }

  Widget _amountCard(_ContribCheck check) {
    final hasError =
        check == _ContribCheck.invalid || check == _ContribCheck.exceeds;

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c, width: w),
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightLavender),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F000000), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('CONTRIBUTION AMOUNT',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w700,
                    color: AppColors.deepPurple,
                  )),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.lightLavender,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('PHP Peso',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepPurple,
                    )),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: TextField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.midnightPurple,
              ),
              decoration: InputDecoration(
                hintText: '0',
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 14, right: 8),
                  child: Text('₱',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.royalPurple,
                      )),
                ),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 0, minHeight: 0),
                enabledBorder:
                    border(hasError ? _red : AppColors.lightLavender),
                focusedBorder: border(
                    hasError ? _red : AppColors.royalPurple, 1.5),
              ),
            ),
          ),
          _feedback(check),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final check = _check;
    final enabled =
        check == _ContribCheck.ok || check == _ContribCheck.completes;
    final ctaText = switch (check) {
      _ContribCheck.invalid => 'Enter valid amount',
      _ContribCheck.exceeds => 'Exceeds Target Amount',
      _ => 'Confirm & Deposit ${pesoExact(_deposit!)}',
    };

    return Dialog(
      backgroundColor: AppColors.background,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.lightLavender),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 358),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text('Add Savings Contribution',
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: AppColors.deepPurple,
                        )),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.lightLavender.withOpacity(0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close,
                          size: 20, color: AppColors.deepPurple),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              _stagger(0, _summaryCard()),
              const SizedBox(height: 14),
              _stagger(1, _amountCard(check)),
              const SizedBox(height: 18),

              // Actions
              _stagger(
                2,
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: enabled ? _submit : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.royalPurple,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppColors.softLavender,
                          disabledForegroundColor: Colors.white,
                          elevation: enabled ? 2 : 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: Text(
                            ctaText,
                            key: ValueKey(ctaText),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 40,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF63587A),
                        ),
                        child: const Text('Cancel',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add Savings Goal dialog
// ---------------------------------------------------------------------------
class NewGoalData {
  const NewGoalData({
    required this.name,
    required this.target,
    required this.deadline,
  });

  final String name;
  final double target;
  final DateTime deadline;
}

/// Shows [dialog] with a custom transition: the backdrop fades in and blurs
/// while the card scales up (with a small overshoot) and slides up.
Future<T?> showAnimatedDialog<T>(BuildContext context, Widget dialog) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: AppColors.midnightPurple.withOpacity(0.55),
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

Future<NewGoalData?> showNewGoalDialog(BuildContext context) =>
    showAnimatedDialog<NewGoalData>(context, const NewGoalDialog());

class NewGoalDialog extends StatefulWidget {
  const NewGoalDialog({super.key});

  @override
  State<NewGoalDialog> createState() => _NewGoalDialogState();
}

class _NewGoalDialogState extends State<NewGoalDialog>
    with TickerProviderStateMixin {
  final _nameCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  DateTime _deadline = DateTime.now().add(const Duration(days: 60));

  bool _nameError = false;
  bool _targetError = false;

  // Animations
  late final AnimationController _enter; // staggered entrance
  late final AnimationController _shake; // shake on validation error
  late final List<Animation<double>> _items;
  bool _shakeName = false;
  bool _shakeTarget = false;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    // 4 items: 3 cards + the action buttons, each starting a bit later.
    _items = List.generate(4, (i) {
      final begin = 0.1 + i * 0.15;
      final end = (begin + 0.45).clamp(0.0, 1.0).toDouble();
      return CurvedAnimation(
        parent: _enter,
        curve: Interval(begin, end, curve: Curves.easeOutCubic),
      );
    });
  }

  @override
  void dispose() {
    _enter.dispose();
    _shake.dispose();
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  /// Fade + slide-up entrance for the [i]-th item.
  Widget _stagger(int i, Widget child) {
    return FadeTransition(
      opacity: _items[i],
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.15),
          end: Offset.zero,
        ).animate(_items[i]),
        child: child,
      ),
    );
  }

  double _shakeDx(bool active) {
    if (!active) return 0;
    final t = _shake.value;
    return math.sin(t * math.pi * 6) * 8 * (1 - t);
  }

  /// Error text that smoothly expands/collapses and cross-fades.
  Widget _errorText(bool show, String message) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topLeft,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: show
            ? Padding(
                key: ValueKey(message),
                padding: const EdgeInsets.only(top: 4),
                child: Text(message, style: _errorStyle),
              )
            : const SizedBox(key: ValueKey('none'), width: double.infinity),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 10),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: AppColors.royalPurple,
                onPrimary: Colors.white,
                surface: Colors.white,
              ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _deadline = picked);
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final target = double.tryParse(_targetCtrl.text) ?? 0;

    final nameBad = name.isEmpty;
    final targetBad = target <= 0;
    setState(() {
      _nameError = nameBad;
      _targetError = targetBad;
      _shakeName = nameBad;
      _shakeTarget = targetBad;
    });
    if (nameBad || targetBad) {
      HapticFeedback.mediumImpact();
      _shake.forward(from: 0);
      return;
    }

    Navigator.pop(
      context,
      NewGoalData(name: name, target: target, deadline: _deadline),
    );
  }

  InputDecoration _fieldDecoration({String? hint}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF7B7487)),
      filled: true,
      fillColor: const Color(0xFFF6F3FF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      enabledBorder: border(AppColors.lightLavender.withOpacity(0.6)),
      focusedBorder: border(AppColors.royalPurple, 2),
    );
  }

  Widget _card({
    required List<Widget> children,
    required int index,
    bool shake = false,
  }) {
    return _stagger(
      index,
      AnimatedBuilder(
        animation: _shake,
        builder: (_, child) => Transform.translate(
          offset: Offset(_shakeDx(shake), 0),
          child: child,
        ),
        child: _cardBox(children: children),
      ),
    );
  }

  Widget _cardBox({required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightLavender),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F000000), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  static const _labelStyle = TextStyle(
    fontSize: 12,
    letterSpacing: 0.6,
    fontWeight: FontWeight.w700,
    color: Color(0xFF5A506B),
  );

  static const _errorStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.error,
  );

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.background,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.lightLavender),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 358),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Add Savings Goal',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: AppColors.deepPurple,
                      )),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.lightLavender.withOpacity(0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close,
                          size: 20, color: AppColors.deepPurple),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Goal name
              _card(index: 0, shake: _shakeName, children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('GOAL NAME', style: _labelStyle),
                    Text('Required',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.royalPurple,
                        )),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: TextField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(
                        fontSize: 14, color: AppColors.midnightPurple),
                    decoration: _fieldDecoration(
                        hint: 'e.g. Mechanical Keyboard, Board Exam Buffer'),
                    onChanged: (_) {
                      if (_nameError) setState(() => _nameError = false);
                    },
                  ),
                ),
                _errorText(_nameError, 'Please enter a savings goal name'),
              ]),
              const SizedBox(height: 14),

              // 2. Target amount
              _card(index: 1, shake: _shakeTarget, children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('TARGET AMOUNT', style: _labelStyle),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.lightLavender,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text('Philippine Peso',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.deepPurple,
                          )),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: TextField(
                    controller: _targetCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: AppColors.midnightPurple,
                    ),
                    decoration: _fieldDecoration(hint: '0.00').copyWith(
                      prefixIcon: const Padding(
                        padding: EdgeInsets.only(left: 14, right: 8),
                        child: Text('₱',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.royalPurple,
                            )),
                      ),
                      prefixIconConstraints:
                          const BoxConstraints(minWidth: 0, minHeight: 0),
                    ),
                    onChanged: (_) {
                      if (_targetError) setState(() => _targetError = false);
                    },
                  ),
                ),
                _errorText(
                    _targetError, 'Target amount must be greater than ₱0'),
              ]),
              const SizedBox(height: 14),

              // 3. Target deadline
              _card(index: 2, children: [
                const Text('TARGET DEADLINE', style: _labelStyle),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F3FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: AppColors.lightLavender.withOpacity(0.6)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_month,
                                size: 20, color: AppColors.royalPurple),
                            const SizedBox(width: 8),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              transitionBuilder: (child, anim) => FadeTransition(
                                opacity: anim,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.4),
                                    end: Offset.zero,
                                  ).animate(anim),
                                  child: child,
                                ),
                              ),
                              child: Text(
                                formatDate(_deadline),
                                key: ValueKey(_deadline),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.deepPurple,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Icon(Icons.edit_calendar,
                            size: 18, color: Color(0xFF7B7487)),
                      ],
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 18),

              // Actions
              _stagger(
                3,
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.check, size: 20),
                  label: const Text('Create Savings Goal',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.royalPurple,
                    foregroundColor: Colors.white,
                    elevation: 3,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF5A506B),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Cancel',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ),
              ),
                  ],
                ),
              ),
            ],
          ),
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
    (Icons.menu, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background.withOpacity(0.95),
        border: Border(
          top: BorderSide(color: AppColors.lavenderBorder.withOpacity(0.8)),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepPurple.withOpacity(0.06),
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
                                    ? AppColors.lightLavender
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Icon(
                                _items[i].$1,
                                size: 22,
                                color: i == index
                                    ? AppColors.royalPurple
                                    : AppColors.mutedPurple,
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
                                    ? AppColors.royalPurple
                                    : AppColors.mutedPurple,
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