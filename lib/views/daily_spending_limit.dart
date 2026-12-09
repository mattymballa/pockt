// 06 - Daily Spending Limit (Spending tab)
import 'package:flutter/material.dart';
import '../features/expenses/services/expense_service.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';
import 'add_expense.dart';

class SpendingTab extends StatelessWidget {
  const SpendingTab({super.key});

  Widget alert(
    Color bg,
    Color border,
    String emoji,
    String title,
    String body,
  ) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: border),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ts(12, w: FontWeight.w700)),
              Text(body, style: ts(12, c: C.bodyText)),
            ],
          ),
        ),
      ],
    ),
  );

  Future<void> deleteExpense(BuildContext context, int index) async {
    if (index >= data.expenses.length) return;

    final expense = data.expenses[index];
    final messenger = ScaffoldMessenger.of(context);

    // Local/sample expenses do not have Firestore document IDs.
    if (expense.id == null) {
      data.expenses.remove(expense);
      data.update();
      return;
    }

    try {
      await ExpenseService().deleteExpense(expense.id!);
    } catch (e) {
      debugPrint('Delete expense failed: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete expense.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: data,
    builder: (context, _) {
      final raw = data.rawPct;
      final left = data.dailyLimit - data.spentToday;

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FadeSlide(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.calendar_today,
                  color: C.royalPurple,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Today, ${fmtDate(DateTime.now())}',
                  style: ts(18, w: FontWeight.w700, c: C.deepPurple),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FadeSlide(
            delayMs: 80,
            child: deepCard(
              Column(
                children: [
                  Text(
                    'REMAINING DAILY LIMIT',
                    style: ts(11, w: FontWeight.w600, c: C.lightLavender),
                  ),
                  const SizedBox(height: 4),
                  CountUp(
                    left < 0 ? 0 : left,
                    style: ts(36, w: FontWeight.w800, c: Colors.white),
                  ),
                  Text('Safe to spend today', style: ts(12, c: C.softLavender)),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Spending Progress',
                        style: ts(11, w: FontWeight.w600, c: C.lightLavender),
                      ),
                      Text(
                        '${(raw.clamp(0.0, 1.0) * 100).round()}% used',
                        style: ts(11, w: FontWeight.w700, c: C.brightLavender),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AnimatedBar(raw),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white12,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Spent Today',
                              style: ts(12, c: C.lightLavender),
                            ),
                            Text(
                              peso(data.spentToday),
                              style: ts(
                                14,
                                w: FontWeight.w700,
                                c: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Daily Limit',
                              style: ts(12, c: C.lightLavender),
                            ),
                            Text(
                              peso(data.dailyLimit),
                              style: ts(
                                14,
                                w: FontWeight.w700,
                                c: C.brightLavender,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${peso(data.remainingAllowance)} Remaining Allowance • $kDays days left',
                    style: ts(11, w: FontWeight.w600, c: C.lightLavender),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Threshold alerts: 80% or more = warning, over 100% = over budget.
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            child: Column(
              children: [
                if (raw > 1)
                  alert(
                    C.errorBg,
                    C.error.withValues(alpha: .3),
                    '🚨',
                    'Over budget',
                    "You're over today's limit by ${peso(-left)}. It will deduct from tomorrow's baon.",
                  )
                else if (raw >= .8)
                  alert(
                    C.pendingBg,
                    C.pendingIcon.withValues(alpha: .4),
                    '⚠️',
                    'Heads up! Near daily limit',
                    "You've used ${(raw * 100).round()}% of today's limit (${peso(left)} remaining). Slow down on non-essentials!",
                  ),
              ],
            ),
          ),

          FadeSlide(
            delayMs: 160,
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    "Today's Recorded Expenses",
                    style: ts(18, w: FontWeight.w700, c: C.deepPurple),
                  ),
                ),
                const SizedBox(width: 8),
                Tag('${data.expenses.length} logged'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < data.expenses.length; i++)
            FadeSlide(
              key: ObjectKey(data.expenses[i]),
              delayMs: 200 + i * 60,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Box(
                  padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.expenses[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(15, w: FontWeight.w600),
                            ),
                            Text(
                              data.expenses[i].time,
                              style: ts(12, c: C.bodyText),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '-${peso(data.expenses[i].amount)}',
                        style: ts(14, w: FontWeight.w700, c: C.error),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.edit,
                          size: 18,
                          color: C.bodyText,
                        ),
                        onPressed: () =>
                            showExpenseDialog(context, edit: data.expenses[i]),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete,
                          size: 18,
                          color: C.bodyText,
                        ),
                        onPressed: () => deleteExpense(context, i),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          PButton('Add Expense', Icons.add, () => showExpenseDialog(context)),
        ],
      );
    },
  );
}
