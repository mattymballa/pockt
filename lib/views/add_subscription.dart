// 9.1 - Add Subscription (pop-up)
import 'package:flutter/material.dart';

import '../features/subscriptions/services/subscription_service.dart';
import '../features/subscriptions/subscription_record.dart';
import 'theme.dart';
import 'widgets.dart';

DateTime _subDialogDayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String _fmtSubDialogDate(DateTime d) {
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

void showSubDialog(BuildContext context, {SubscriptionRecord? edit}) =>
    showPopup(context, SubDialog(edit: edit));

class SubDialog extends StatefulWidget {
  final SubscriptionRecord? edit;
  const SubDialog({super.key, this.edit});
  @override
  State<SubDialog> createState() => _SubDialogState();
}

class _SubDialogState extends State<SubDialog> {
  final SubscriptionService _subscriptionService = SubscriptionService();

  late final TextEditingController name = TextEditingController(
    text: widget.edit?.subscriptionName ?? '',
  );
  late final TextEditingController amount = TextEditingController(
    text: widget.edit == null
        ? ''
        : (widget.edit!.paymentAmountCentavos / 100.0).toStringAsFixed(2),
  );
  late String cycle =
      SubscriptionRecord.normalizeBillingCycle(widget.edit?.billingCycle) ??
      'Monthly';
  late DateTime due =
      widget.edit?.nextDueDate ??
      _subDialogDayOnly(DateTime.now()).add(const Duration(days: 14));
  bool submitted = false, saving = false, done = false;

  double? get value => double.tryParse(amount.text.trim());

  int? get paymentAmountCentavos {
    final v = value;
    if (v == null) return null;
    return (v * 100).round();
  }

  Future<void> save() async {
    setState(() => submitted = true);
    final cents = paymentAmountCentavos;
    if (name.text.trim().isEmpty || cents == null || cents <= 0) return;
    setState(() => saving = true);

    try {
      final trimmedName = name.text.trim();
      final existing = widget.edit;

      if (existing != null) {
        final previousCycle =
            SubscriptionRecord.normalizeBillingCycle(existing.billingCycle) ??
            existing.billingCycle.trim();
        final dueChanged =
            _subDialogDayOnly(due) != _subDialogDayOnly(existing.nextDueDate);
        final cycleChanged = cycle != previousCycle;
        final resetPaid = existing.isPaid && (dueChanged || cycleChanged);

        await _subscriptionService.updateSubscription(
          subscriptionId: existing.id,
          subscriptionName: trimmedName,
          paymentAmountCentavos: cents,
          billingCycle: cycle,
          nextDueDate: due,
          isActive: existing.isActive,
          resetPaidForNewCycle: resetPaid,
        );
      } else {
        await _subscriptionService.createSubscription(
          subscriptionName: trimmedName,
          paymentAmountCentavos: cents,
          billingCycle: cycle,
          nextDueDate: due,
        );
      }

      if (!mounted) return;
      setState(() {
        saving = false;
        done = true;
      });
      await Future.delayed(const Duration(milliseconds: 400));
      if (mounted) Navigator.pop(context);
    } on SubscriptionServiceException catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, e.message);
    } on StateError {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, 'Please sign in first to save a subscription.');
    }
  }

  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    super.dispose();
  }

  Widget segment(String t) {
    final sel = cycle == t;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => cycle = t),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: sel ? C.royalPurple : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            t,
            style: ts(
              12,
              w: sel ? FontWeight.w700 : FontWeight.w500,
              c: sel ? Colors.white : C.bodyText,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cents = paymentAmountCentavos;
    final daysAway = _subDialogDayOnly(
      due,
    ).difference(_subDialogDayOnly(DateTime.now())).inDays;

    return Dialog(
      backgroundColor: C.background,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.edit == null
                      ? 'Add Subscription'
                      : 'Edit Subscription',
                  style: ts(18, w: FontWeight.w700, c: C.deepPurple),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: C.deepPurple),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Field(
              'Subscription Name *',
              name,
              icon: Icons.edit_note,
              hint: 'e.g., Spotify Student, Canva Pro',
              error: submitted && name.text.trim().isEmpty
                  ? 'Subscription name is required'
                  : null,
            ),
            const SizedBox(height: 12),
            Field(
              'Payment Amount (PHP) *',
              amount,
              prefix: '₱ ',
              hint: '0.00',
              type: const TextInputType.numberWithOptions(decimal: true),
              error: submitted && (cents == null || cents <= 0)
                  ? 'Amount must be greater than ₱0'
                  : null,
            ),
            const SizedBox(height: 12),
            Box(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Billing Cycle',
                    style: ts(12, w: FontWeight.w600, c: C.deepPurple),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: C.segmentBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        for (final c in SubscriptionRecord.allowedBillingCycles)
                          segment(c),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Box(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month,
                    color: C.royalPurple,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Next Due Date', style: ts(11, c: C.bodyText)),
                        Text(
                          '${_fmtSubDialogDate(due)}, ${due.year} • in $daysAway days',
                          style: ts(12, w: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: due,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) setState(() => due = d);
                    },
                    child: Text(
                      'Change',
                      style: ts(12, w: FontWeight.w600, c: C.royalPurple),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PButton(
              done ? 'Saved!' : (saving ? 'Saving...' : 'Save Subscription'),
              done
                  ? Icons.done_all
                  : (saving ? Icons.sync : Icons.check_circle),
              () {
                if (!saving && !done) save();
              },
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: ts(13, w: FontWeight.w600, c: C.bodyText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
