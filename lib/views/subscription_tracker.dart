// 9 - Subscription Tracker
import 'package:flutter/material.dart';

import '../features/subscriptions/services/subscription_service.dart';
import '../features/subscriptions/subscription_record.dart';
import 'add_subscription.dart';
import 'theme.dart';
import 'widgets.dart';

enum _SubFilter { all, dueSoon, overdue }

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

int _daysUntilDue(SubscriptionRecord s) {
  final today = _subDayOnly(DateTime.now());
  final dueDay = _subDayOnly(s.nextDueDate);
  return dueDay.difference(today).inDays;
}

bool _isOverdue(SubscriptionRecord s) {
  if (!s.isActive) return false;
  return _daysUntilDue(s) < 0;
}

bool _isDueSoon(SubscriptionRecord s) {
  if (s.isSettledForCurrentCycle || !s.isActive) return false;

  final daysUntilDue = _daysUntilDue(s);
  return daysUntilDue >= 0 && daysUntilDue <= 7;
}

double _monthlyEquivalentPesos(SubscriptionRecord s) {
  final amountPesos = s.paymentAmountCentavos / 100.0;

  switch (s.billingCycle.toLowerCase()) {
    case 'weekly':
      return amountPesos * (52.0 / 12.0);
    case 'annually':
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

  _SubFilter _filter = _SubFilter.all;
  String? _busySubscriptionId;

  @override
  void initState() {
    super.initState();
    _syncExistingPayments();
  }

  Future<void> _syncExistingPayments() async {
    try {
      final count = await _subscriptionService
          .syncExistingSubscriptionPaymentsToExpenses();

      debugPrint(
        'Subscription expense sync completed. Payments checked: $count',
      );
    } catch (e) {
      debugPrint('Subscription expense sync failed: $e');
    }
  }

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
        'Paid ${s.subscriptionName}! Expense recorded. Next due date rolled to ${_fmtSubDate(result.nextDueDate)}.',
      );
    } on SubscriptionServiceException catch (e) {
      if (!mounted) return;
      snack(context, e.message);
    } on StateError {
      if (!mounted) return;
      snack(context, 'Please sign in first to record a subscription payment.');
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Payment was saved, but expense recording failed: $e');
    } finally {
      if (mounted) setState(() => _busySubscriptionId = null);
    }
  }

  Future<void> _confirmAndCancel(SubscriptionRecord s) async {
    if (_busySubscriptionId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: C.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Cancel ${s.subscriptionName}?',
          style: ts(17, w: FontWeight.w700, c: C.deepPurple),
        ),
        content: Text(
          'This will stop active reminders and mark this subscription as cancelled.',
          style: ts(13, c: C.bodyText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Keep Subscription',
              style: ts(13, w: FontWeight.w600, c: C.bodyText),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'Cancel Subscription',
              style: ts(13, w: FontWeight.w700, c: C.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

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

  Widget _statusBadge(SubscriptionRecord s) {
    if (s.isSettledForCurrentCycle) {
      return const Tag('Paid', bg: C.paidBg, fg: C.paidText);
    }

    if (_isOverdue(s)) {
      return const Tag('Overdue', bg: C.errorBg, fg: C.error);
    }

    if (_isDueSoon(s)) {
      return const Tag('Due Soon', bg: C.pendingBg, fg: C.pendingText);
    }

    return const Tag('Upcoming', bg: C.surfaceLow);
  }

  Widget card(SubscriptionRecord s) {
    final settled = s.isSettledForCurrentCycle;
    final overdue = _isOverdue(s);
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
                    Icon(
                      overdue ? Icons.event_busy : Icons.calendar_today,
                      size: 15,
                      color: overdue ? C.error : C.bodyText,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      overdue
                          ? 'Overdue since ${_fmtSubDate(s.nextDueDate)}'
                          : 'Next due ${_fmtSubDate(s.nextDueDate)}',
                      style: ts(
                        12,
                        w: overdue ? FontWeight.w600 : FontWeight.w400,
                        c: overdue ? C.error : C.bodyText,
                      ),
                    ),
                  ],
                ),
                _statusBadge(s),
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
                      _confirmAndCancel(s);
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
                      snapshot.error.toString(),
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
        final overdueList = all.where(_isOverdue).toList(growable: false);

        final shown = switch (_filter) {
          _SubFilter.all => all,
          _SubFilter.dueSoon => dueSoonList,
          _SubFilter.overdue => overdueList,
        };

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
                                    _isOverdue(unpaid.first)
                                        ? 'Overdue bill'
                                        : 'Next upcoming bill',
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
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  chip(
                    'All (${all.length})',
                    Icons.apps,
                    _filter == _SubFilter.all,
                    () => setState(() => _filter = _SubFilter.all),
                  ),
                  chip(
                    'Due Soon (${dueSoonList.length})',
                    Icons.schedule,
                    _filter == _SubFilter.dueSoon,
                    () => setState(() => _filter = _SubFilter.dueSoon),
                  ),
                  chip(
                    'Overdue (${overdueList.length})',
                    Icons.event_busy,
                    _filter == _SubFilter.overdue,
                    () => setState(() => _filter = _SubFilter.overdue),
                  ),
                ],
              ),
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
                    Text(switch (_filter) {
                      _SubFilter.all => 'No active subscriptions yet',
                      _SubFilter.dueSoon => 'No subscriptions due soon',
                      _SubFilter.overdue => 'No overdue subscriptions',
                    }, style: ts(15, w: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      switch (_filter) {
                        _SubFilter.all =>
                          'Add a recurring bill so auto-debits never catch you off guard.',
                        _SubFilter.dueSoon =>
                          'No active renewals due within the next 7 days.',
                        _SubFilter.overdue =>
                          'All active subscription due dates are up to date.',
                      },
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
