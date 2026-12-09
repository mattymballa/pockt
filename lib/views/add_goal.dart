// 07.1 - Add / Edit Savings Goal (pop-up)
import 'package:flutter/material.dart';

import '../features/savings/savings_goal.dart';
import '../features/savings/services/savings_service.dart';
import 'theme.dart';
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

void showGoalDialog(BuildContext context, {SavingsGoal? edit}) =>
    showPopup(context, GoalDialog(edit: edit));

class GoalDialog extends StatefulWidget {
  final SavingsGoal? edit;
  const GoalDialog({super.key, this.edit});

  @override
  State<GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<GoalDialog> {
  final SavingsService _savingsService = SavingsService();
  static const kinds = [
    'Trip',
    'Gadget',
    'Event',
    'Safety',
    'School',
    'General',
  ];
  static const kindIcons = [
    Icons.beach_access,
    Icons.laptop_mac,
    Icons.confirmation_number,
    Icons.shield,
    Icons.school,
    Icons.savings,
  ];

  late final TextEditingController name = TextEditingController(
    text: widget.edit?.goalName ?? '',
  );
  late final TextEditingController amount = TextEditingController(
    text: widget.edit == null
        ? ''
        : (widget.edit!.targetAmountCentavos / 100.0).toStringAsFixed(2),
  );
  late DateTime due =
      widget.edit?.deadline ??
      _dayOnly(DateTime.now()).add(const Duration(days: 30));
  int kind = kinds.length - 1;
  bool submitted = false, saving = false, done = false;

  static String _peso(double v) =>
      '₱${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

  double? get value => double.tryParse(amount.text.trim());

  int? get targetCentavos {
    final v = value;
    if (v == null) return null;
    return (v * 100).round();
  }

  String? get amountError {
    if (!submitted) return null;
    final cents = targetCentavos;
    if (cents == null || cents <= 0) {
      return 'Amount must be greater than ₱0';
    }
    final e = widget.edit;
    if (e != null && cents < e.currentBalanceCentavos) {
      return "Can't be lower than the ${_peso(e.currentBalanceCentavos / 100.0)} already saved";
    }
    return null;
  }

  Future<void> save() async {
    setState(() => submitted = true);
    if (name.text.trim().isEmpty || amountError != null) return;
    setState(() => saving = true);

    try {
      final trimmedName = name.text.trim();
      final cents = targetCentavos!;
      final e = widget.edit;

      if (e != null) {
        await _savingsService.updateSavingsGoal(
          goalId: e.id,
          goalName: trimmedName,
          targetAmountCentavos: cents,
          deadline: due,
        );
      } else {
        await _savingsService.createSavingsGoal(
          goalName: trimmedName,
          targetAmountCentavos: cents,
          deadline: due,
        );
      }

      if (!mounted) return;
      setState(() {
        saving = false;
        done = true;
      });
      await Future.delayed(const Duration(milliseconds: 400));
      if (mounted) Navigator.pop(context);
    } on SavingsServiceException catch (err) {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, err.message);
    } on StateError {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, 'Please sign in first to save a savings goal.');
    }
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
        decoration: BoxDecoration(
          color: sel ? C.royalPurple : C.lightLavender,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              kindIcons[i],
              size: 16,
              color: sel ? Colors.white : C.deepPurple,
            ),
            const SizedBox(width: 6),
            Text(
              kinds[i],
              style: ts(
                12,
                w: FontWeight.w600,
                c: sel ? Colors.white : C.deepPurple,
              ),
            ),
          ],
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.edit == null ? 'Add Savings Goal' : 'Edit Savings Goal',
                style: ts(18, w: FontWeight.w700, c: C.deepPurple),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: C.deepPurple),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          Field(
            'Goal Name *',
            name,
            icon: Icons.flag,
            hint: 'e.g., Mechanical Keyboard, Board Exam Buffer',
            error: submitted && name.text.trim().isEmpty
                ? 'Please enter a savings goal name'
                : null,
          ),
          const SizedBox(height: 12),
          Field(
            'Target Amount (PHP) *',
            amount,
            prefix: '₱ ',
            hint: '0.00',
            type: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) {
              if (submitted) setState(() {});
            },
            error: amountError,
          ),
          const SizedBox(height: 12),
          Box(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Goal Type',
                  style: ts(12, w: FontWeight.w600, c: C.deepPurple),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (int i = 0; i < kinds.length; i++) kindChip(i),
                  ],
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
                      Text('Target Deadline', style: ts(11, c: C.bodyText)),
                      Text(
                        '${_fmtFull(due)} • in ${_dayOnly(due).difference(_dayOnly(DateTime.now())).inDays} days',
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
            done
                ? 'Saved!'
                : (saving
                      ? 'Saving...'
                      : (widget.edit == null
                            ? 'Create Savings Goal'
                            : 'Save Changes')),
            done ? Icons.done_all : (saving ? Icons.sync : Icons.check_circle),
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
