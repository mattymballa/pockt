// 9.1 - Add Subscription (pop-up)
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';

void showSubDialog(BuildContext context, {Sub? edit}) => showPopup(context, SubDialog(edit: edit));

class SubDialog extends StatefulWidget {
  final Sub? edit;
  const SubDialog({super.key, this.edit});
  @override
  State<SubDialog> createState() => _SubDialogState();
}

class _SubDialogState extends State<SubDialog> {
  late final name = TextEditingController(text: widget.edit?.name ?? '');
  late final amount = TextEditingController(text: widget.edit?.amount.toStringAsFixed(2) ?? '');
  late String cycle = widget.edit?.cycle ?? 'Monthly';
  late DateTime due = widget.edit?.due ?? DateTime.now().add(const Duration(days: 14));
  bool submitted = false, saving = false, done = false;

  double? get value => double.tryParse(amount.text.trim());

  Future<void> save() async {
    setState(() => submitted = true);
    if (name.text.trim().isEmpty || value == null || value! <= 0) return;
    setState(() => saving = true);

    // TODO(BACKEND): create/update the subscription on the server, then schedule a
    // local/push reminder before the due date (if "Subscription reminders" is on).
    await Future.delayed(const Duration(milliseconds: 500)); // fake network delay

    if (widget.edit != null) {
      widget.edit!
        ..name = name.text.trim()
        ..amount = value!
        ..cycle = cycle
        ..due = due;
    } else {
      data.subs.add(Sub(name.text.trim(), value!, cycle, due));
    }
    data.update();
    if (!mounted) return;
    setState(() {
      saving = false;
      done = true;
    });
    await Future.delayed(const Duration(milliseconds: 400));
    if (mounted) Navigator.pop(context);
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
          decoration: BoxDecoration(color: sel ? C.royalPurple : Colors.transparent, borderRadius: BorderRadius.circular(8)),
          child: Text(t, style: ts(12, w: sel ? FontWeight.w700 : FontWeight.w500, c: sel ? Colors.white : C.bodyText)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: C.background,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(widget.edit == null ? 'Add Subscription' : 'Edit Subscription', style: ts(18, w: FontWeight.w700, c: C.deepPurple)),
              IconButton(icon: const Icon(Icons.close, color: C.deepPurple), onPressed: () => Navigator.pop(context)),
            ]),
            Field('Subscription Name *', name,
                icon: Icons.edit_note,
                hint: 'e.g., Spotify Student, Canva Pro',
                error: submitted && name.text.trim().isEmpty ? 'Subscription name is required' : null),
            const SizedBox(height: 12),
            Field('Payment Amount (PHP) *', amount,
                prefix: '₱ ',
                hint: '0.00',
                type: const TextInputType.numberWithOptions(decimal: true),
                error: submitted && (value == null || value! <= 0) ? 'Amount must be greater than ₱0' : null),
            const SizedBox(height: 12),
            Box(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Billing Cycle', style: ts(12, w: FontWeight.w600, c: C.deepPurple)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: C.segmentBg, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [segment('Weekly'), segment('Monthly'), segment('Annually')]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Box(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(children: [
                const Icon(Icons.calendar_month, color: C.royalPurple, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Next Due Date', style: ts(11, c: C.bodyText)),
                    Text('${fmtDate(due)}, ${due.year} • in ${due.difference(DateTime.now()).inDays} days', style: ts(12, w: FontWeight.w700)),
                  ]),
                ),
                TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(context: context, initialDate: due, firstDate: DateTime(2020), lastDate: DateTime(2100));
                    if (d != null) setState(() => due = d);
                  },
                  child: Text('Change', style: ts(12, w: FontWeight.w600, c: C.royalPurple)),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            PButton(
              done ? 'Saved!' : (saving ? 'Saving...' : 'Save Subscription'),
              done ? Icons.done_all : (saving ? Icons.sync : Icons.check_circle),
              () {
                if (!saving && !done) save();
              },
            ),
            TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel', style: ts(13, w: FontWeight.w600, c: C.bodyText))),
          ]),
        ),
      );
}
