// 9 - Subscription Tracker
import 'package:flutter/material.dart';

import '../features/subscriptions/services/subscription_service.dart';
import '../features/subscriptions/subscription_record.dart';
import 'add_subscription.dart';
import 'theme.dart';
import 'widgets.dart';

DateTime _subDayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String _fmtSubDate(DateTime d) {
  const months = [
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
  return '${months[d.month - 1]} ${d.day}';
}

String _pesoSub(double v) =>
    '₱${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

bool _isDueSoon(SubscriptionRecord s) {
  if (s.isSettledForCurrentCycle || !s.isActive) return false;
  final daysUntilDue = _subDayOnly(
    s.nextDueDate,
  ).difference(_subDayOnly(DateTime.now())).inDays;
  return daysUntilDue <= 7;
}

double _monthlyEquivalentPesos(SubscriptionRecord s) {
  final amountPesos = s.paymentAmountCentavos / 100.0;
  switch (s.billingCycle.toLowerCase()) {
    case 'weekly':
      return amountPesos * (52.0 / 12.0);
    case 'annually':
    case 'yearly':
      return amountPesos / 12.0;
    case 'monthly':
    default:
      return amountPesos;
  }
}

String _unitLabel(String billingCycle) {
  switch (billingCycle.toLowerCase()) {
    case 'weekly':
      return 'per week';
    case 'annually':
    case 'yearly':
      return 'per year';
    case 'monthly':
    default:
      return 'per month';
  }
}

class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key});
  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  final SubscriptionService _subscriptionService = SubscriptionService();
  bool dueOnly = false;
  String? _busySubscriptionId;

  Widget chip(String t, IconData ic, bool sel, VoidCallback f) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Pressable(
      onTap: f,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: sel ? C.royalPurple : C.lightLavender,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ic, size: 16, color: sel ? Colors.white : C.deepPurple),
            const SizedBox(width: 6),
            Text(
              t,
              style: ts(
                12,
                w: FontWeight.w600,
                c: sel ? Colors.white : C.deepPurple,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _handleMarkPaid(SubscriptionRecord s) async {
    if (s.isSettledForCurrentCycle || _busySubscriptionId != null) return;
    setState(() => _busySubscriptionId = s.id);
    try {
      final result = await _subscriptionService.markSubscriptionPaid(
        subscriptionId: s.id,
        paidAt: DateTime.now(),
      );
      if (!mounted) return;
      snack(
        context,
        'Paid ${s.subscriptionName}! Next due date rolled to ${_fmtSubDate(result.nextDueDate)}.',
      );
    } on SubscriptionServiceException catch (e) {
      if (!mounted) return;
      snack(context, e.message);
    } on StateError {
      if (!mounted) return;
      snack(context, 'Please sign in first to record a subscription payment.');
    } finally {
      if (mounted) setState(() => _busySubscriptionId = null);
    }
  }

  Future<void> _handleCancel(SubscriptionRecord s) async {
    if (_busySubscriptionId != null) return;
    setState(() => _busySubscriptionId = s.id);
    try {
      await _subscriptionService.cancelSubscription(s.id);
      if (!mounted) return;
      snack(context, 'Cancelled ${s.subscriptionName}.');
    } on SubscriptionServiceException catch (e) {
      if (!mounted) return;
      snack(context, e.message);
    } on StateError {
      if (!mounted) return;
      snack(context, 'Please sign in first to cancel a subscription.');
    } finally {
      if (mounted) setState(() => _busySubscriptionId = null);
    }
  }

  Widget card(SubscriptionRecord s) {
    final settled = s.isSettledForCurrentCycle;
    final dueSoon = _isDueSoon(s);
    final isBusy = _busySubscriptionId == s.id;
    final amountPesos = s.paymentAmountCentavos / 100.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Box(
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.subscriptionName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ts(14, w: FontWeight.w700),
                      ),
                      Text(s.billingCycle, style: ts(12, c: C.bodyText)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _pesoSub(amountPesos),
                      style: ts(14, w: FontWeight.w700, c: C.deepPurple),
                    ),
                    Text(
                      _unitLabel(s.billingCycle),
                      style: ts(11, c: C.bodyText),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today,
                      size: 15,
                      color: C.bodyText,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Next due ${_fmtSubDate(s.nextDueDate)}',
                      style: ts(12, c: C.bodyText),
                    ),
                  ],
                ),
                settled
                    ? const Tag('Paid', bg: C.paidBg, fg: C.paidText)
                    : (dueSoon
                          ? const Tag(
                              'Due Soon',
                              bg: C.pendingBg,
                              fg: C.pendingText,
                            )
                          : const Tag('Upcoming', bg: C.surfaceLow)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Pressable(
                    onTap: settled || isBusy ? () {} : () => _handleMarkPaid(s),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      height: 36,
                      decoration: BoxDecoration(
                        color: settled ? C.royalPurple : C.lightLavender,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            settled
                                ? Icons.done_all
                                : (isBusy ? Icons.sync : Icons.check_circle),
                            size: 16,
                            color: settled ? Colors.white : C.deepPurple,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            settled
                                ? 'Settled'
                                : (isBusy ? 'Recording...' : 'Mark as Paid'),
                            style: ts(
                              12,
                              w: FontWeight.w600,
                              c: settled ? Colors.white : C.deepPurple,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: C.deepPurple),
                  onSelected: (v) {
                    if (v == 'edit') {
                      showSubDialog(context, edit: s);
                    } else {
                      _handleCancel(s);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit', style: ts(13)),
                    ),
                    PopupMenuItem(
                      value: 'cancel',
                      child: Text('Cancel Sub', style: ts(13, c: C.error)),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leadingWidth: 56,
      leading: const Center(child: RoundBack()),
      title: Text(
        'Subscriptions',
        style: ts(18, w: FontWeight.w700, c: C.deepPurple),
      ),
    ),
    body: StreamBuilder<List<SubscriptionRecord>>(
      stream: _subscriptionService.watchSubscriptions(activeOnly: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Box(
                child: Column(
                  children: [
                    const Dot(
                      Icons.error_outline,
                      size: 48,
                      bg: C.lightLavender,
                      fg: C.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Could not load subscriptions',
                      style: ts(16, w: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Please check your sign-in status or connection and try again.',
                      textAlign: TextAlign.center,
                      style: ts(12, c: C.bodyText),
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        final all = snapshot.data ?? <SubscriptionRecord>[];
        final dueSoonList = all.where(_isDueSoon).toList(growable: false);
        final shown = dueOnly ? dueSoonList : all;
        final total = all.fold<double>(
          0.0,
          (t, s) => t + _monthlyEquivalentPesos(s),
        );
        final unpaid = all.where((s) => !s.isSettledForCurrentCycle).toList()
          ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FadeSlide(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.event_repeat,
                        color: C.royalPurple,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'RECURRING COMMITMENTS',
                        style: ts(12, w: FontWeight.w700, c: C.royalPurple),
                      ),
                    ],
                  ),
                  Text(
                    'Never get surprised by auto-debits',
                    style: ts(14, c: C.bodyText),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FadeSlide(
              delayMs: 80,
              child: deepCard(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'UPCOMING SUBSCRIPTION BILLS',
                            style: ts(
                              11,
                              w: FontWeight.w700,
                              c: C.lightLavender,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tag(
                          '${all.length} Active',
                          bg: Colors.white24,
                          fg: Colors.white,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        CountUp(
                          total,
                          style: ts(32, w: FontWeight.w700, c: Colors.white),
                        ),
                        const SizedBox(width: 6),
                        Text('per month', style: ts(14, c: C.lightLavender)),
                      ],
                    ),
                    if (unpaid.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Dot(
                              Icons.notifications_active,
                              size: 32,
                              bg: C.surfaceLow,
                              fg: C.royalPurple,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Next upcoming bill',
                                    style: ts(11, c: C.bodyText),
                                  ),
                                  Text(
                                    '${unpaid.first.subscriptionName} • ${_pesoSub(unpaid.first.paymentAmountCentavos / 100.0)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ts(
                                      12,
                                      w: FontWeight.w700,
                                      c: C.deepPurple,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Tag('Due ${_fmtSubDate(unpaid.first.nextDueDate)}'),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                chip(
                  'All (${all.length})',
                  Icons.apps,
                  !dueOnly,
                  () => setState(() => dueOnly = false),
                ),
                chip(
                  'Due Soon (${dueSoonList.length})',
                  Icons.schedule,
                  dueOnly,
                  () => setState(() => dueOnly = true),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Active Subscriptions',
                  style: ts(16, w: FontWeight.w600, c: C.deepPurple),
                ),
                Text('${shown.length} tracked', style: ts(12, c: C.bodyText)),
              ],
            ),
            const SizedBox(height: 10),
            if (snapshot.connectionState == ConnectionState.waiting &&
                all.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (shown.isEmpty)
              Box(
                child: Column(
                  children: [
                    const Dot(
                      Icons.event_repeat,
                      size: 48,
                      bg: C.lightLavender,
                      fg: C.royalPurple,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      dueOnly
                          ? 'No subscriptions due soon'
                          : 'No active subscriptions yet',
                      style: ts(15, w: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dueOnly
                          ? 'You are all caught up on upcoming renewals.'
                          : 'Add a recurring bill so auto-debits never catch you off guard.',
                      textAlign: TextAlign.center,
                      style: ts(12, c: C.bodyText),
                    ),
                  ],
                ),
              )
            else
              for (int i = 0; i < shown.length; i++)
                FadeSlide(
                  key: ValueKey(shown[i].id),
                  delayMs: 120 + i * 60,
                  child: card(shown[i]),
                ),
            const SizedBox(height: 6),
            PButton(
              'Add New Subscription',
              Icons.add,
              () => showSubDialog(context),
            ),
          ],
        );
      },
    ),
  );
}
