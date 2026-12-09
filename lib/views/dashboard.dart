// 04 - Main Dashboard (Home tab)
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';
import 'add_expense.dart';
import 'allowance_setup.dart';
import 'subscription_tracker.dart';
import 'transaction_history.dart';

class HomeTab extends StatelessWidget {
  final ValueChanged<int> onTab; // switches the bottom-nav tab
  const HomeTab({super.key, required this.onTab});

  Widget pill(
    String t,
    IconData ic,
    VoidCallback f, {
    bool filled = false,
  }) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Pressable(
      onTap: f,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: filled ? C.royalPurple : C.surfaceLow,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: filled ? C.royalPurple : C.lightLavender),
          boxShadow: filled
              ? [
                  BoxShadow(
                    color: C.royalPurple.withValues(alpha: .3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Icon(ic, size: 18, color: filled ? Colors.white : C.royalPurple),
            const SizedBox(width: 8),
            Text(
              t,
              style: ts(
                14,
                w: FontWeight.w600,
                c: filled ? Colors.white : C.midnightPurple,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget tx(
    IconData ic,
    String t,
    String sub,
    String amt, {
    bool income = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Dot(
          ic,
          bg: income ? C.lightLavender : C.surfaceLow,
          fg: income ? C.royalPurple : C.deepPurple,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ts(15, w: FontWeight.w600),
              ),
              Text(sub, style: ts(12, c: income ? C.royalPurple : C.bodyText)),
            ],
          ),
        ),
        Text(
          amt,
          style: ts(
            14,
            w: FontWeight.w700,
            c: income ? C.royalPurple : C.midnightPurple,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: data,
    builder: (context, _) {
      final now = DateTime.now();
      final pct = data.rawPct.clamp(0.0, 1.0).toDouble();
      final unpaid = data.subs.where((s) => !s.paid).toList()
        ..sort((a, b) => a.due.compareTo(b.due));
      final recent = data.transactions.take(3).toList();
      final g = data.topGoal; // nearest-deadline savings goal
      final owed = data.activeUtang;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FadeSlide(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Magandang araw, ${data.firstName}! ☀️',
                  style: ts(20, w: FontWeight.w700),
                ),
                Text(
                  '${weekdays[now.weekday - 1]}, ${fmtDate(now)} • Week 4 of Term',
                  style: ts(12, w: FontWeight.w600, c: C.bodyText),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Hero card — or the empty state for a brand-new user with no allowance yet.
          FadeSlide(
            delayMs: 80,
            child: data.allowance <= 0
                ? Box(
                    child: Column(
                      children: [
                        const Dot(
                          Icons.tune,
                          size: 48,
                          bg: C.lightLavender,
                          fg: C.royalPurple,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No allowance set yet',
                          style: ts(16, w: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Set your weekly baon to automatically calculate safe daily spending.',
                          textAlign: TextAlign.center,
                          style: ts(12, c: C.bodyText),
                        ),
                        const SizedBox(height: 14),
                        PButton(
                          'Set your allowance',
                          Icons.tune,
                          () => go(context, const AllowanceScreen()),
                        ),
                      ],
                    ),
                  )
                : deepCard(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.account_balance_wallet,
                              color: C.lightLavender,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'REMAINING ALLOWANCE',
                              style: ts(
                                12,
                                w: FontWeight.w600,
                                c: C.lightLavender,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        CountUp(
                          data.remainingAllowance,
                          style: ts(32, w: FontWeight.w800, c: Colors.white),
                        ),
                        Text.rich(
                          TextSpan(
                            style: ts(12, c: C.lightLavender),
                            children: [
                              TextSpan(
                                text:
                                    'Daily limit: ${peso(data.dailyLimit)} • ',
                              ),
                              TextSpan(
                                text: '${peso(data.spentToday)} spent',
                                style: ts(
                                  12,
                                  w: FontWeight.w700,
                                  c: Colors.white,
                                ),
                              ),
                              const TextSpan(text: ' today'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        AnimatedBar(pct),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${(pct * 100).round()}% of daily cap used',
                              style: ts(
                                11,
                                w: FontWeight.w600,
                                c: C.lightLavender,
                              ),
                            ),
                            Text(
                              '${peso(data.remainingToday < 0 ? 0 : data.remainingToday)} safe to spend',
                              style: ts(
                                11,
                                w: FontWeight.w700,
                                c: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),

          FadeSlide(delayMs: 160, child: sectionLabel('Quick Actions')),
          FadeSlide(
            delayMs: 200,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  pill(
                    'Expense',
                    Icons.add_circle,
                    () => showExpenseDialog(context),
                    filled: true,
                  ),
                  pill('Savings', Icons.savings, () => onTab(2)),
                  pill('Utang', Icons.handshake, () => onTab(3)),
                  pill(
                    'Subscription',
                    Icons.credit_card,
                    () => go(context, const SubscriptionsScreen()),
                  ),
                ],
              ),
            ),
          ),

          FadeSlide(delayMs: 240, child: sectionLabel('Snapshots')),
          // Savings goal + Utang numbers come from data.goals / data.utang
          // (TODO(BACKEND): load them from the savings / utang tables).
          FadeSlide(
            delayMs: 280,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onTab(2),
                      child: Box(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Dot(
                                  g?.icon ?? Icons.savings,
                                  size: 34,
                                  bg: C.lightLavender,
                                  fg: C.royalPurple,
                                ),
                                if (g != null)
                                  SizedBox(
                                    width: 34,
                                    height: 34,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        TweenAnimationBuilder<double>(
                                          tween: Tween(begin: 0, end: g.pct),
                                          duration: const Duration(
                                            milliseconds: 1000,
                                          ),
                                          curve: Curves.easeOutCubic,
                                          builder: (_, v, _) =>
                                              CircularProgressIndicator(
                                                value: v,
                                                strokeWidth: 3.5,
                                                backgroundColor:
                                                    C.lightLavender,
                                                color: C.royalPurple,
                                              ),
                                        ),
                                        Text(
                                          '${(g.pct * 100).round()}%',
                                          style: ts(9, w: FontWeight.w800),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const Spacer(),
                            Text('Savings Goal', style: ts(11, c: C.bodyText)),
                            Text(
                              g?.name ?? 'No goal yet',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(18, w: FontWeight.w700),
                            ),
                            if (g != null)
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${shortPeso(g.saved)} ',
                                      style: ts(
                                        12,
                                        w: FontWeight.w700,
                                        c: C.royalPurple,
                                      ),
                                    ),
                                    TextSpan(
                                      text: '/ ${shortPeso(g.target)}',
                                      style: ts(12, c: C.bodyText),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Text(
                                'Tap to add one',
                                style: ts(12, c: C.bodyText),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onTab(3),
                      child: Box(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Dot(
                                  Icons.handshake,
                                  size: 34,
                                  fg: C.royalPurple,
                                ),
                                Tag('${owed.length} Active'),
                              ],
                            ),
                            const Spacer(),
                            Text(
                              'Utang & Ambagan',
                              style: ts(11, c: C.bodyText),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Maniningil:',
                                  style: ts(12, c: C.bodyText),
                                ),
                                Flexible(
                                  child: Text(
                                    '+${peso(data.toCollect)}',
                                    overflow: TextOverflow.ellipsis,
                                    style: ts(
                                      12,
                                      w: FontWeight.w700,
                                      c: C.royalPurple,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Babayaran:',
                                  style: ts(12, c: C.bodyText),
                                ),
                                Flexible(
                                  child: Text(
                                    '-${peso(data.toPay)}',
                                    overflow: TextOverflow.ellipsis,
                                    style: ts(
                                      12,
                                      w: FontWeight.w700,
                                      c: C.error,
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
                ],
              ),
            ),
          ),
          if (unpaid.isNotEmpty) ...[
            const SizedBox(height: 12),
            FadeSlide(
              delayMs: 320,
              child: Pressable(
                scale: .98,
                onTap: () => go(context, const SubscriptionsScreen()),
                child: Box(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Dot(Icons.queue_music, fg: C.royalPurple),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    unpaid.first.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ts(15, w: FontWeight.w700),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Tag(
                                  'Due ${fmtDate(unpaid.first.due)}',
                                  bg: C.errorBg,
                                  fg: C.error,
                                ),
                              ],
                            ),
                            Text(
                              'Next subscription due • ${peso(unpaid.first.amount)}${unpaid.first.unit.replaceAll(' ', '')}',
                              style: ts(12, c: C.bodyText),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: C.royalPurple),
                    ],
                  ),
                ),
              ),
            ),
          ],

          FadeSlide(delayMs: 360, child: sectionLabel('Recent Transactions')),
          FadeSlide(
            delayMs: 400,
            child: Box(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: recent.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No transactions yet. Add an expense to get started.',
                        textAlign: TextAlign.center,
                        style: ts(12, c: C.bodyText),
                      ),
                    )
                  : Column(
                      children: [
                        for (int i = 0; i < recent.length; i++) ...[
                          tx(
                            recent[i].icon,
                            recent[i].title,
                            '${dayLabel(recent[i].at)}, ${fmtTime(recent[i].at)}',
                            '${recent[i].amount > 0 ? '+' : '-'}${peso(recent[i].amount.abs())}',
                            income: recent[i].amount > 0,
                          ),
                          if (i < recent.length - 1)
                            const Divider(height: 1, color: C.lightLavender),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 8),
          FadeSlide(
            delayMs: 440,
            child: PButton(
              'View All Transactions',
              Icons.arrow_forward,
              () => go(context, const TransactionHistoryScreen()),
              soft: true,
            ),
          ),
        ],
      );
    },
  );
}
