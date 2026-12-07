// 08.2 - Record Payment (pop-up)
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';
import 'utang_tracker.dart' show UtangStyle;

void showPaymentDialog(BuildContext context, Utang u) => showPopup(context, PaymentDialog(u: u));

class PaymentDialog extends StatefulWidget {
  final Utang u;
  const PaymentDialog({super.key, required this.u});
  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  Utang get u => widget.u;
  // Starts as "pay in full", like the design.
  late final amount = TextEditingController(text: u.balance.toStringAsFixed(2));
  DateTime date = dayOnly(DateTime.now());
  bool saving = false, done = false;

  double? get value => double.tryParse(amount.text.trim());
  bool get invalid => value == null || value! <= 0;
  bool get exceeds => !invalid && value! > u.balance + .005;
  bool get valid => !invalid && !exceeds;
  double get newBalance => invalid ? u.balance : (u.balance - value! < 0 ? 0.0 : u.balance - value!);
  bool get settles => valid && newBalance <= .005;
  bool get isToday => date == dayOnly(DateTime.now());

  Future<void> save() async {
    if (!valid || saving || done) return;
    final v = value!;
    setState(() => saving = true);

    // TODO(BACKEND): save the payment (utang id, amount, date) on the server and update the
    // record from the response. Enforce "cannot exceed remaining balance" server-side too.
    await Future.delayed(const Duration(milliseconds: 600)); // fake network delay

    u.payments.add(UtangPayment(v, DateTime(date.year, date.month, date.day, DateTime.now().hour, DateTime.now().minute)));
    data.update();
    if (!mounted) return;
    setState(() {
      saving = false;
      done = true;
    });
    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    Navigator.pop(context);
    snack(context, 'Payment recorded for ${u.person}! 🎉');
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Widget metric(String l, String v, {Color? c}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.toUpperCase(), style: ts(10, c: C.bodyText)),
          const SizedBox(height: 2),
          Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w700, c: c ?? C.midnightPurple)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final st = UtangStyle.of(u.status);
    final paidFrac = u.original <= 0 ? 0.0 : (u.paid / u.original).clamp(0.0, 1.0).toDouble();
    final err = invalid
        ? 'Amount must be greater than ₱0'
        : (exceeds ? 'Payment cannot exceed the remaining balance of ${peso(u.balance)}' : null);

    return Dialog(
      backgroundColor: C.background,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Record Payment', style: ts(18, w: FontWeight.w700, c: C.deepPurple)),
            IconButton(icon: const Icon(Icons.close, color: C.deepPurple), onPressed: () => Navigator.pop(context)),
          ]),

          // Debt summary
          Box(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Initials(u.initials, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(u.person, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w700)),
                    Text(u.lent ? 'Pautang (You Lent)' : 'Inutang (You Borrowed)', style: ts(11, c: C.bodyText)),
                  ]),
                ),
                Tag(st.label, bg: st.bg, fg: st.text),
              ]),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: C.surfaceLow, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  metric('Original', peso(u.original)),
                  metric('Remaining', peso(u.balance), c: C.deepPurple),
                  metric('Due Date', fmtFull(u.due)),
                ]),
              ),
              const SizedBox(height: 10),
              SoftBar(paidFrac),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Flexible(child: Text('✓ ${peso(u.paid)} paid of ${peso(u.original)}', overflow: TextOverflow.ellipsis, style: ts(11, w: FontWeight.w600, c: C.royalPurple))),
                const SizedBox(width: 8),
                Text('${peso(u.balance)} remaining', style: ts(11, c: C.bodyText)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),

          // Payment amount
          Box(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('PAYMENT AMOUNT', style: ts(11, w: FontWeight.w700, c: C.bodyText)),
                Pressable(
                  onTap: () => setState(() => amount.text = u.balance.toStringAsFixed(2)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: C.surfaceLow, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.softLavender)),
                    child: Text('✓ Pay in full (${peso(u.balance)})', style: ts(11, w: FontWeight.w600, c: C.royalPurple)),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Field('', amount,
                  prefix: '₱ ',
                  hint: '0.00',
                  type: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  error: err),
            ]),
          ),
          const SizedBox(height: 12),

          // Payment date
          Box(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(children: [
              const Icon(Icons.calendar_today, color: C.royalPurple, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Payment Date', style: ts(11, c: C.bodyText)),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(isToday ? 'Today, ${fmtFull(date)}' : fmtFull(date), key: ValueKey(date), style: ts(13, w: FontWeight.w700)),
                  ),
                ]),
              ),
              TextButton(
                onPressed: () async {
                  final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2020), lastDate: dayOnly(DateTime.now()));
                  if (d != null) setState(() => date = d);
                },
                child: Text('Change', style: ts(12, w: FontWeight.w600, c: C.royalPurple)),
              ),
            ]),
          ),
          const SizedBox(height: 12),

          // Remaining balance preview
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: C.surfaceLow, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.softLavender)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(
                child: Row(children: [
                  const Dot(Icons.account_balance_wallet, size: 30, bg: C.lightLavender, fg: C.deepPurple),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Remaining balance:', style: ts(11, c: C.bodyText)),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Text(peso(newBalance), key: ValueKey(newBalance), style: ts(14, w: FontWeight.w700, c: C.deepPurple)),
                      ),
                    ]),
                  ),
                ]),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                switchInCurve: Curves.easeOutBack,
                transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                child: settles ? const Tag('Marked as Paid ✓', key: ValueKey('paid'), bg: C.confirmPurple, fg: Colors.white) : const SizedBox(key: ValueKey('open')),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: valid || saving || done ? 1 : .5,
            child: PButton(
              done ? 'Payment Recorded!' : (saving ? 'Recording...' : 'Confirm & Record Payment'),
              done ? Icons.done_all : (saving ? Icons.sync : Icons.check_circle),
              save,
            ),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel', style: ts(13, w: FontWeight.w600, c: C.bodyText))),
        ]),
      ),
    );
  }
}
