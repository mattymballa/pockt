// 07.1 - Add / Edit Savings Goal (pop-up)
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';

void showGoalDialog(BuildContext context, {Goal? edit}) => showPopup(context, GoalDialog(edit: edit));

class GoalDialog extends StatefulWidget {
  final Goal? edit;
  const GoalDialog({super.key, this.edit});
  @override
  State<GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<GoalDialog> {
  static const kinds = ['Trip', 'Gadget', 'Event', 'Safety', 'School', 'General'];
  static const kindIcons = [Icons.beach_access, Icons.laptop_mac, Icons.confirmation_number, Icons.shield, Icons.school, Icons.savings];

  late final name = TextEditingController(text: widget.edit?.name ?? '');
  late final amount = TextEditingController(text: widget.edit == null ? '' : widget.edit!.target.toStringAsFixed(2));
  late DateTime due = widget.edit?.due ?? dayOnly(DateTime.now()).add(const Duration(days: 30));
  late int kind = _initialKind();
  bool submitted = false, saving = false, done = false;

  int _initialKind() {
    final e = widget.edit;
    if (e == null) return kinds.length - 1;
    final i = kindIcons.indexOf(e.icon);
    return i < 0 ? kinds.length - 1 : i;
  }

  double? get value => double.tryParse(amount.text.trim());

  String? get amountError {
    if (!submitted) return null;
    if (value == null || value! <= 0) return 'Amount must be greater than ₱0';
    final e = widget.edit;
    if (e != null && value! < e.saved - .005) return "Can't be lower than the ${peso(e.saved)} already saved";
    return null;
  }

  Future<void> save() async {
    setState(() => submitted = true);
    if (name.text.trim().isEmpty || amountError != null) return;
    setState(() => saving = true);

    // TODO(BACKEND): create/update the savings goal on the server.
    await Future.delayed(const Duration(milliseconds: 500)); // fake network delay

    final e = widget.edit;
    if (e != null) {
      e
        ..name = name.text.trim()
        ..target = value!
        ..due = due
        ..icon = kindIcons[kind]
        ..category = kinds[kind];
      if (e.done && e.completedOn == null) e.completedOn = DateTime.now();
      if (!e.done) e.completedOn = null;
    } else {
      data.goals.add(Goal(name.text.trim(), kinds[kind], kindIcons[kind], 0, value!, due));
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

  Widget kindChip(int i) {
    final sel = kind == i;
    return Pressable(
      onTap: () => setState(() => kind = i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: sel ? C.royalPurple : C.lightLavender, borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(kindIcons[i], size: 16, color: sel ? Colors.white : C.deepPurple),
          const SizedBox(width: 6),
          Text(kinds[i], style: ts(12, w: FontWeight.w600, c: sel ? Colors.white : C.deepPurple)),
        ]),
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
              Text(widget.edit == null ? 'Add Savings Goal' : 'Edit Savings Goal', style: ts(18, w: FontWeight.w700, c: C.deepPurple)),
              IconButton(icon: const Icon(Icons.close, color: C.deepPurple), onPressed: () => Navigator.pop(context)),
            ]),
            Field('Goal Name *', name,
                icon: Icons.flag,
                hint: 'e.g., Mechanical Keyboard, Board Exam Buffer',
                error: submitted && name.text.trim().isEmpty ? 'Please enter a savings goal name' : null),
            const SizedBox(height: 12),
            Field('Target Amount (PHP) *', amount,
                prefix: '₱ ',
                hint: '0.00',
                type: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) {
                  if (submitted) setState(() {});
                },
                error: amountError),
            const SizedBox(height: 12),
            Box(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Goal Type', style: ts(12, w: FontWeight.w600, c: C.deepPurple)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [for (int i = 0; i < kinds.length; i++) kindChip(i)]),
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
                    Text('Target Deadline', style: ts(11, c: C.bodyText)),
                    Text('${fmtFull(due)} • in ${dayOnly(due).difference(dayOnly(DateTime.now())).inDays} days', style: ts(12, w: FontWeight.w700)),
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
              done ? 'Saved!' : (saving ? 'Saving...' : (widget.edit == null ? 'Create Savings Goal' : 'Save Changes')),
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
