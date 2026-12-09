// 08.2 - Record Payment (pop-up)
import 'package:flutter/material.dart';

import '../features/utang/utang_record.dart';
import '../features/utang/services/utang_service.dart';
import 'theme.dart';
import 'utang_tracker.dart' show UtangStyle, initialsOf, visualStatusOf;
import 'widgets.dart';

DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String _fmtFull(DateTime d) {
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
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

String _peso(double v) =>
    '₱${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

void showPaymentDialog(BuildContext context, UtangRecord u) =>
    showPopup(context, PaymentDialog(u: u));

class PaymentDialog extends StatefulWidget {
  final UtangRecord u;
  const PaymentDialog({super.key, required this.u});
  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  final UtangService _utangService = UtangService();
  UtangRecord get u => widget.u;

  late final TextEditingController amount = TextEditingController(
    text: (u.outstandingBalanceCentavos / 100.0).toStringAsFixed(2),
  );
  DateTime date = _dayOnly(DateTime.now());
  bool saving = false, done = false;

  double? get value => double.tryParse(amount.text.trim());

  int? get paymentCentavos {
    final v = value;
    if (v == null) return null;
    return (v * 100).round();
  }

  bool get invalid {
    final cents = paymentCentavos;
    return cents == null || cents <= 0;
  }

  bool get exceeds =>
      !invalid && paymentCentavos! > u.outstandingBalanceCentavos;
  bool get valid => !invalid && !exceeds;

  int get newBalanceCentavos {
    if (invalid) return u.outstandingBalanceCentavos;
    final next = u.outstandingBalanceCentavos - paymentCentavos!;
    return next < 0 ? 0 : next;
  }

  bool get settles => valid && newBalanceCentavos == 0;
  bool get isToday => date == _dayOnly(DateTime.now());

  Future<void> save() async {
    if (!valid || saving || done) return;
    final cents = paymentCentavos!;
    setState(() => saving = true);

    try {
      final now = DateTime.now();
      final paidAt = DateTime(
        date.year,
        date.month,
        date.day,
        now.hour,
        now.minute,
      );

      await _utangService.recordPayment(
        utangId: u.id,
        amountCentavos: cents,
        paidAt: paidAt,
      );

      if (!mounted) return;
      setState(() {
        saving = false;
        done = true;
      });
      await Future.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      Navigator.pop(context);
      snack(context, 'Payment recorded for ${u.personName}! 🎉');
    } on UtangServiceException catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, e.message);
    } on StateError {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, 'Please sign in first to record a payment.');
    }
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Widget metric(String l, String v, {Color? c}) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.toUpperCase(), style: ts(10, c: C.bodyText)),
        const SizedBox(height: 2),
        Text(
          v,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ts(12, w: FontWeight.w700, c: c ?? C.midnightPurple),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final vs = visualStatusOf(u);
    final st = UtangStyle.of(vs);
    final originalPesos = u.totalAmountCentavos / 100.0;
    final paidPesos = u.paidAmountCentavos / 100.0;
    final balancePesos = u.outstandingBalanceCentavos / 100.0;
    final newBalancePesos = newBalanceCentavos / 100.0;

    final err = invalid
        ? 'Amount must be greater than ₱0'
        : (exceeds
              ? 'Payment cannot exceed the remaining balance of ${_peso(balancePesos)}'
              : null);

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
                  'Record Payment',
                  style: ts(18, w: FontWeight.w700, c: C.deepPurple),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: C.deepPurple),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),

            // Debt summary
            Box(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Initials(initialsOf(u.personName), size: 36),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.personName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(15, w: FontWeight.w700),
                            ),
                            Text(
                              u.isLent
                                  ? 'Pautang (You Lent)'
                                  : 'Inutang (You Borrowed)',
                              style: ts(11, c: C.bodyText),
                            ),
                          ],
                        ),
                      ),
                      Tag(st.label, bg: st.bg, fg: st.text),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: C.surfaceLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        metric('Original', _peso(originalPesos)),
                        metric(
                          'Remaining',
                          _peso(balancePesos),
                          c: C.deepPurple,
                        ),
                        metric(
                          'Due Date',
                          u.dueDate != null ? _fmtFull(u.dueDate!) : 'None',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SoftBar(u.progressRatio),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '✓ ${_peso(paidPesos)} paid of ${_peso(originalPesos)}',
                          overflow: TextOverflow.ellipsis,
                          style: ts(11, w: FontWeight.w600, c: C.royalPurple),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_peso(balancePesos)} remaining',
                        style: ts(11, c: C.bodyText),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Payment amount
            Box(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'PAYMENT AMOUNT',
                        style: ts(11, w: FontWeight.w700, c: C.bodyText),
                      ),
                      Pressable(
                        onTap: () => setState(
                          () => amount.text = balancePesos.toStringAsFixed(2),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: C.surfaceLow,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: C.softLavender),
                          ),
                          child: Text(
                            '✓ Pay in full (${_peso(balancePesos)})',
                            style: ts(11, w: FontWeight.w600, c: C.royalPurple),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Field(
                    '',
                    amount,
                    prefix: '₱ ',
                    hint: '0.00',
                    type: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    error: err,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Payment date
            Box(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today,
                    color: C.royalPurple,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Payment Date', style: ts(11, c: C.bodyText)),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            isToday
                                ? 'Today, ${_fmtFull(date)}'
                                : _fmtFull(date),
                            key: ValueKey(date),
                            style: ts(13, w: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(2020),
                        lastDate: _dayOnly(DateTime.now()),
                      );
                      if (d != null) setState(() => date = d);
                    },
                    child: Text(
                      'Change',
                      style: ts(12, w: FontWeight.w600, c: C.royalPurple),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Remaining balance preview
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: C.surfaceLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: C.softLavender),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      children: [
                        const Dot(
                          Icons.account_balance_wallet,
                          size: 30,
                          bg: C.lightLavender,
                          fg: C.deepPurple,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Remaining balance:',
                                style: ts(11, c: C.bodyText),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: Text(
                                  _peso(newBalancePesos),
                                  key: ValueKey(newBalanceCentavos),
                                  style: ts(
                                    14,
                                    w: FontWeight.w700,
                                    c: C.deepPurple,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutBack,
                    transitionBuilder: (w, a) =>
                        ScaleTransition(scale: a, child: w),
                    child: settles
                        ? const Tag(
                            'Marked as Paid ✓',
                            key: ValueKey('paid'),
                            bg: C.confirmPurple,
                            fg: Colors.white,
                          )
                        : const SizedBox(key: ValueKey('open')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: valid || saving || done ? 1 : .5,
              child: PButton(
                done
                    ? 'Payment Recorded!'
                    : (saving ? 'Recording...' : 'Confirm & Record Payment'),
                done
                    ? Icons.done_all
                    : (saving ? Icons.sync : Icons.check_circle),
                save,
              ),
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
