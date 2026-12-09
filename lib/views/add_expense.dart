// 6.1 - Add Expense (pop-up)
import 'package:flutter/material.dart';

import '../features/expenses/services/expense_service.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';

void showExpenseDialog(BuildContext context, {Expense? edit}) =>
    showPopup(context, ExpenseDialog(edit: edit));

class ExpenseDialog extends StatefulWidget {
  final Expense? edit;

  const ExpenseDialog({super.key, this.edit});

  @override
  State<ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<ExpenseDialog> {
  late final amount = TextEditingController(
    text: widget.edit?.amount.toStringAsFixed(2) ?? '',
  );

  late final desc = TextEditingController(text: widget.edit?.title ?? '');

  TimeOfDay time = TimeOfDay.now();

  bool submitted = false;
  bool saving = false;
  bool done = false;

  double? get value => double.tryParse(amount.text.trim());

  Future<void> save() async {
    setState(() => submitted = true);

    if (value == null || value! <= 0 || desc.text.trim().isEmpty) {
      return;
    }

    final title = desc.text.trim();
    final amountValue = value!;
    final centavos = (amountValue * 100).round();

    final now = DateTime.now();
    final expenseAt = DateTime(
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );

    final edit = widget.edit;

    setState(() => saving = true);

    try {
      if (edit == null) {
        await ExpenseService().addExpense(
          amountCentavos: centavos,
          description: title,
          expenseAt: expenseAt,
        );
      } else {
        // Sample expenses have no Firestore ID, so edit locally.
        if (edit.id != null) {
          await ExpenseService().updateExpense(
            expenseId: edit.id!,
            amountCentavos: centavos,
            description: title,
            expenseAt: edit.expenseAt,
          );
        }

        edit
          ..title = title
          ..amount = amountValue;
      }

      data.update();
    } catch (e) {
      debugPrint('Save expense failed: $e');

      if (!mounted) return;

      setState(() => saving = false);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save expense: $e')));

      return;
    }

    if (!mounted) return;

    setState(() {
      saving = false;
      done = true;
    });

    await Future.delayed(const Duration(milliseconds: 450));

    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    amount.dispose();
    desc.dispose();
    super.dispose();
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
                widget.edit == null ? 'Add Expense' : 'Edit Expense',
                style: ts(18, w: FontWeight.w700, c: C.deepPurple),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: C.deepPurple),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          Box(
            child: Field(
              'AMOUNT (HALAGA)',
              amount,
              prefix: '₱ ',
              hint: '0.00',
              type: const TextInputType.numberWithOptions(decimal: true),
              error: submitted && (value == null || value! <= 0)
                  ? 'Amount must be greater than ₱0'
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Box(
            child: Column(
              children: [
                Field(
                  'DESCRIPTION / PURPOSE',
                  desc,
                  icon: Icons.edit_note,
                  hint: 'e.g., Campus Kainan Lunch',
                  error: submitted && desc.text.trim().isEmpty
                      ? 'Please enter an expense description'
                      : null,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.only(left: 12),
                  decoration: BoxDecoration(
                    color: C.chipBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.lightLavender),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today,
                        size: 18,
                        color: C.royalPurple,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Today, ${fmtDate(DateTime.now())} • '
                          '${widget.edit?.time ?? time.format(context)}',
                          style: ts(13),
                        ),
                      ),
                      TextButton(
                        onPressed: widget.edit != null
                            ? null
                            : () async {
                                final t = await showTimePicker(
                                  context: context,
                                  initialTime: time,
                                );

                                if (t != null) {
                                  setState(() => time = t);
                                }
                              },
                        child: Text(
                          'Change',
                          style: ts(12, w: FontWeight.w600, c: C.royalPurple),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PButton(
            done ? 'Logged!' : (saving ? 'Recording...' : 'Save Expense'),
            done ? Icons.done_all : (saving ? Icons.sync : Icons.check_circle),
            () {
              if (!saving && !done) save();
            },
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: ts(13, c: C.bodyText)),
          ),
        ],
      ),
    ),
  );
}
