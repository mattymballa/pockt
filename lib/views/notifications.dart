// Notifications Screen (connected to AppData & MainShell)
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';
import 'subscription_tracker.dart';

enum NotifCategory { spending, savings, utang, subscriptions }

class AppNotification {
  final String id;
  final NotifCategory category;
  final String title;
  final String sourceLabel;
  final String timeLabel;
  final String body;
  final String? highlightAmount;
  final String? secondaryHighlight;
  final String actionLabel;
  final IconData icon;
  final IconData? actionIcon;
  final Color accentColor;
  final Color iconBg;
  final Color iconFg;
  final bool isToday;
  final int
  targetTab; // 1 = Spending, 2 = Savings, 3 = Utang, -1 = SubscriptionsScreen

  const AppNotification({
    required this.id,
    required this.category,
    required this.title,
    required this.sourceLabel,
    required this.timeLabel,
    required this.body,
    required this.actionLabel,
    required this.icon,
    required this.accentColor,
    required this.iconBg,
    required this.iconFg,
    required this.isToday,
    required this.targetTab,
    this.highlightAmount,
    this.secondaryHighlight,
    this.actionIcon,
  });
}

class NotificationsScreen extends StatefulWidget {
  /// Pass `(tabIndex) => setState(() => i = tabIndex)` from `MainShell`
  /// so tapping "Check Limit", "View Goal", or "View Utang" switches tabs directly.
  final ValueChanged<int>? onSelectTab;

  const NotificationsScreen({super.key, this.onSelectTab});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _selectedFilter = 'all';
  final Set<String> _readIds = {'goal_top', 'utang_settled'};

  static const _filters = [
    ('all', 'All'),
    ('spending', 'Spending'),
    ('savings', 'Savings'),
    ('utang', 'Utang'),
    ('subscriptions', 'Subscriptions'),
  ];

  /// Builds dynamic notifications straight from `AppData` so numbers, names,
  /// and due dates stay synced with the rest of your app.
  List<AppNotification> _buildFeed() {
    final items = <AppNotification>[];

    // 1. Subscriptions due soon (Today)
    final upcomingSubs = data.subs.where((s) => s.dueSoon).toList()
      ..sort((a, b) => a.due.compareTo(b.due));
    for (final s in upcomingSubs) {
      final days = s.due.difference(dayOnly(DateTime.now())).inDays;
      final dueText = days <= 0
          ? 'today'
          : (days == 1 ? 'tomorrow' : 'in $days days');
      items.add(
        AppNotification(
          id: 'sub_${s.name}',
          category: NotifCategory.subscriptions,
          title: '${s.name} auto-debit $dueText',
          sourceLabel: 'Subscriptions',
          timeLabel: '10 mins ago',
          body:
              '${peso(s.amount)} will be charged on ${fmtDate(s.due)} from your budget.',
          actionLabel: 'View Subscription',
          icon: Icons.schedule,
          accentColor: const Color(0xFFF2B84B),
          iconBg: C.pendingBg,
          iconFg: C.pendingIcon,
          isToday: true,
          targetTab: -1,
        ),
      );
    }

    // 2. Daily spending cap alert (Today)
    if (data.spentToday > 0) {
      final remaining = data.remainingToday < 0 ? 0.0 : data.remainingToday;
      items.add(
        AppNotification(
          id: 'spending_daily',
          category: NotifCategory.spending,
          title: data.rawPct >= 1.0
              ? 'Daily Spending Cap Reached'
              : 'Approaching Daily Spending Cap',
          sourceLabel: 'Daily Allowance Guard',
          timeLabel: '2 hours ago',
          body:
              "You've spent ${peso(data.spentToday)} today. ${peso(remaining)} remaining.",
          highlightAmount: peso(data.spentToday),
          secondaryHighlight: peso(remaining),
          actionLabel: 'Check Limit',
          actionIcon: Icons.tune,
          icon: Icons.speed,
          accentColor: C.error,
          iconBg: C.errorBg,
          iconFg: C.error,
          isToday: true,
          targetTab: 1,
        ),
      );
    }

    // 3. Overdue / active Utang reminders (Today)
    final overdueUtang = data.activeUtang
        .where((u) => u.status == UtangStatus.overdue)
        .toList();
    for (final u in overdueUtang) {
      items.add(
        AppNotification(
          id: 'utang_overdue_${u.person}',
          category: NotifCategory.utang,
          title: u.lent
              ? '${u.person} repayment overdue'
              : 'Payment to ${u.person} overdue',
          sourceLabel: 'Barkada Utang',
          timeLabel: '3 hours ago',
          body: '${peso(u.balance)} balance was due on ${fmtFull(u.due)}.',
          actionLabel: 'View Utang',
          icon: Icons.error,
          accentColor: C.error,
          iconBg: C.errorBg,
          iconFg: C.error,
          isToday: true,
          targetTab: 3,
        ),
      );
    }

    // 4. Top active savings goal milestone (Earlier)
    final top = data.topGoal;
    if (top != null) {
      final lastDeposit = top.deposits.isNotEmpty
          ? top.deposits.first.amount
          : top.saved;
      items.add(
        AppNotification(
          id: 'goal_top',
          category: NotifCategory.savings,
          title: '${top.name} reached ${(top.pct * 100).round()}%',
          sourceLabel: 'Goals',
          timeLabel: top.deposits.isNotEmpty
              ? '${dayLabel(top.deposits.first.at)} at ${fmtTime(top.deposits.first.at)}'
              : 'Yesterday',
          body:
              'Your ${peso(lastDeposit)} contribution pushed you toward your ${peso(top.target)} target.',
          highlightAmount: peso(lastDeposit),
          actionLabel: 'View Goal',
          icon: Icons.savings,
          accentColor: C.royalPurple,
          iconBg: C.lightLavender,
          iconFg: C.royalPurple,
          isToday: false,
          targetTab: 2,
        ),
      );
    }

    // 5. Recent utang payment activity (Earlier)
    final paidRecords = data.utang.where((u) => u.payments.isNotEmpty).toList();
    if (paidRecords.isNotEmpty) {
      final recent = paidRecords.last;
      final lastPay = recent.payments.last;
      items.add(
        AppNotification(
          id: 'utang_settled',
          category: NotifCategory.utang,
          title: recent.lent
              ? '${recent.person} repaid ${peso(lastPay.amount)}'
              : 'You paid ${recent.person} ${peso(lastPay.amount)}',
          sourceLabel: 'Ambagan & Utang',
          timeLabel: '${dayLabel(lastPay.at)} at ${fmtTime(lastPay.at)}',
          body: recent.isPaid
              ? '${recent.note} settled in full!'
              : '${recent.note} updated. Balance down to ${peso(recent.balance)}.',
          highlightAmount: peso(recent.balance),
          actionLabel: 'View Utang',
          icon: Icons.payments,
          accentColor: C.brightLavender,
          iconBg: C.lightLavender,
          iconFg: C.royalPurple,
          isToday: false,
          targetTab: 3,
        ),
      );
    }

    return items;
  }

  void _handleAction(AppNotification item) {
    setState(() => _readIds.add(item.id));
    if (item.targetTab == -1) {
      go(context, const SubscriptionsScreen());
      return;
    }
    Navigator.pop(context);
    widget.onSelectTab?.call(item.targetTab);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const Center(child: RoundBack()),
        title: Text(
          'Notifications',
          style: ts(20, w: FontWeight.w700, c: C.midnightPurple),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.close, color: C.bodyText, size: 22),
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: data,
        builder: (context, _) {
          final allItems = _buildFeed();
          final unreadTotal = allItems
              .where((n) => !_readIds.contains(n.id))
              .length;
          final filtered = _selectedFilter == 'all'
              ? allItems
              : allItems
                    .where((n) => n.category.name == _selectedFilter)
                    .toList();

          final todayItems = filtered.where((n) => n.isToday).toList();
          final earlierItems = filtered.where((n) => !n.isToday).toList();
          final todayUnread = todayItems
              .where((n) => !_readIds.contains(n.id))
              .length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              // Action Bar: Unread summary + Mark all as read
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: C.chipBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.lightLavender),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: unreadTotal > 0
                                ? C.royalPurple
                                : C.mutedPurple,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          unreadTotal == 0
                              ? '0 unread notifications'
                              : '$unreadTotal unread',
                          style: ts(
                            14,
                            w: FontWeight.w600,
                            c: unreadTotal > 0 ? C.royalPurple : C.bodyText,
                          ),
                        ),
                      ],
                    ),
                    Pressable(
                      onTap: unreadTotal == 0
                          ? null
                          : () {
                              setState(() {
                                for (final item in allItems) {
                                  _readIds.add(item.id);
                                }
                              });
                              snack(
                                context,
                                'All notifications marked as read',
                              );
                            },
                      child: Row(
                        children: [
                          Icon(
                            unreadTotal == 0 ? Icons.check : Icons.done_all,
                            size: 16,
                            color: unreadTotal == 0
                                ? C.mutedPurple
                                : C.royalPurple,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            unreadTotal == 0
                                ? 'All caught up'
                                : 'Mark all as read',
                            style: ts(
                              12,
                              w: FontWeight.w600,
                              c: unreadTotal == 0
                                  ? C.mutedPurple
                                  : C.royalPurple,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Horizontal Filter Chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final (key, label) = _filters[idx];
                    final active = _selectedFilter == key;
                    return Pressable(
                      onTap: () => setState(() => _selectedFilter = key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: active ? C.royalPurple : C.chipBg,
                          borderRadius: BorderRadius.circular(999),
                          border: active
                              ? null
                              : Border.all(color: C.lightLavender),
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color: C.royalPurple.withValues(alpha: .22),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          label,
                          style: ts(
                            12,
                            w: FontWeight.w600,
                            c: active ? Colors.white : C.bodyText,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),

              // Empty State when filter yields 0 items
              if (filtered.isEmpty)
                FadeSlide(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 40,
                      horizontal: 16,
                    ),
                    child: Column(
                      children: [
                        const Dot(
                          Icons.notifications_paused,
                          size: 64,
                          bg: C.chipBg,
                          fg: C.mutedPurple,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'All quiet here!',
                          style: ts(20, w: FontWeight.w600, c: C.royalPurple),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "No updates under this category right now. You're completely up to date with your allowances and reminders.",
                          textAlign: TextAlign.center,
                          style: ts(14, w: FontWeight.w400, c: C.bodyText),
                        ),
                        const SizedBox(height: 18),
                        Pressable(
                          onTap: () => setState(() => _selectedFilter = 'all'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: C.royalPurple,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'View All Notifications',
                              style: ts(
                                12,
                                w: FontWeight.w600,
                                c: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Today Section
              if (todayItems.isNotEmpty) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Today',
                      style: ts(20, w: FontWeight.w700, c: C.midnightPurple),
                    ),
                    if (todayUnread > 0)
                      Tag('$todayUnread unread', bg: C.errorBg, fg: C.error),
                  ],
                ),
                const SizedBox(height: 12),
                for (int idx = 0; idx < todayItems.length; idx++)
                  FadeSlide(
                    delayMs: idx * 60,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _NotifCard(
                        item: todayItems[idx],
                        unread: !_readIds.contains(todayItems[idx].id),
                        onTapCard: () =>
                            setState(() => _readIds.add(todayItems[idx].id)),
                        onTapAction: () => _handleAction(todayItems[idx]),
                      ),
                    ),
                  ),
              ],

              // Earlier Section
              if (earlierItems.isNotEmpty) ...[
                if (todayItems.isNotEmpty) const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Earlier',
                      style: ts(20, w: FontWeight.w700, c: C.midnightPurple),
                    ),
                    Text(
                      'Historical updates',
                      style: ts(12, w: FontWeight.w400, c: C.mutedPurple),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (int idx = 0; idx < earlierItems.length; idx++)
                  FadeSlide(
                    delayMs: (todayItems.length + idx) * 60,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _NotifCard(
                        item: earlierItems[idx],
                        unread: !_readIds.contains(earlierItems[idx].id),
                        onTapCard: () =>
                            setState(() => _readIds.add(earlierItems[idx].id)),
                        onTapAction: () => _handleAction(earlierItems[idx]),
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _NotifCard extends StatelessWidget {
  final AppNotification item;
  final bool unread;
  final VoidCallback onTapCard;
  final VoidCallback onTapAction;

  const _NotifCard({
    required this.item,
    required this.unread,
    required this.onTapCard,
    required this.onTapAction,
  });

  @override
  Widget build(BuildContext context) {
    final isPrimaryCta = item.targetTab == -1 || item.targetTab == 2;
    return GestureDetector(
      onTap: onTapCard,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.lightLavender),
          boxShadow: [
            BoxShadow(
              color: C.chipText.withValues(alpha: .06),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Colored left accent strip from the Stitch card
                Container(width: 6, color: item.accentColor),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: item.iconBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(item.icon, size: 20, color: item.iconFg),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ts(
                                        16,
                                        w: FontWeight.w600,
                                        c: C.midnightPurple,
                                      ),
                                    ),
                                  ),
                                  if (unread) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(top: 5),
                                      decoration: const BoxDecoration(
                                        color: C.royalPurple,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item.timeLabel} • ${item.sourceLabel}',
                                style: ts(
                                  11,
                                  w: FontWeight.w700,
                                  c: C.mutedPurple,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.body,
                                style: ts(
                                  14,
                                  w: FontWeight.w400,
                                  c: C.bodyText,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Pressable(
                                onTap: onTapAction,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isPrimaryCta
                                        ? C.royalPurple
                                        : C.chipBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: isPrimaryCta
                                        ? null
                                        : Border.all(color: C.lightLavender),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (item.actionIcon != null) ...[
                                        Icon(
                                          item.actionIcon,
                                          size: 16,
                                          color: isPrimaryCta
                                              ? Colors.white
                                              : C.royalPurple,
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Text(
                                        item.actionLabel,
                                        style: ts(
                                          12,
                                          w: FontWeight.w600,
                                          c: isPrimaryCta
                                              ? Colors.white
                                              : C.royalPurple,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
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
