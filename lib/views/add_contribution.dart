// 07.2 - Add Savings Contribution (pop-up)
import 'package:flutter/material.dart';

import '../features/savings/savings_goal.dart';
import '../features/savings/services/savings_service.dart';
import 'theme.dart';
import 'widgets.dart';

void showContributionDialog(BuildContext context, SavingsGoal goal) =>
    showPopup(context, ContributionDialog(initial: goal));

enum _Check { invalid, exceeds, completes, ok }

class ContributionDialog extends StatefulWidget {
  final SavingsGoal initial;
  const ContributionDialog({super.key, required this.initial});

  @override
  State<ContributionDialog> createState() => _ContributionDialogState();
}

class _ContributionDialogState extends State<ContributionDialog> {
  final SavingsService _savingsService = SavingsService();
  late SavingsGoal g = widget.initial;
  late final TextEditingController amount = TextEditingController(
    text: _fmt(_remainingPesos < 500.0 ? _remainingPesos : 500.0),
  );
  bool options = false, saving = false, done = false;

  double get _savedPesos => g.currentBalanceCentavos / 100.0;
  double get _targetPesos => g.targetAmountCentavos / 100.0;
  double get _remainingPesos => g.remainingAmountCentavos / 100.0;

  static String _peso(double v) =>
      '₱${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  double? get value => double.tryParse(amount.text.trim());

  int? get amountCentavos {
    final v = value;
    if (v == null) return null;
    return (v * 100).round();
  }

  _Check get check {
    final cents = amountCentavos;
    if (cents == null || cents <= 0) return _Check.invalid;
    if (cents > g.remainingAmountCentavos) return _Check.exceeds;
    if (cents == g.remainingAmountCentavos) return _Check.completes;
    return _Check.ok;
  }

  bool get valid => check == _Check.ok || check == _Check.completes;

  Future<void> save() async {
    if (!valid || saving || done) return;
    final cents = amountCentavos!;
    final pesoValue = cents / 100.0;
    setState(() => saving = true);

    try {
      final completed = await _savingsService.addContribution(
        goalId: g.id,
        amountCentavos: cents,
        contributedAt: DateTime.now(),
      );

      if (!mounted) return;
      setState(() {
        g = SavingsGoal(
          id: g.id,
          goalName: g.goalName,
          targetAmountCentavos: g.targetAmountCentavos,
          currentBalanceCentavos: g.currentBalanceCentavos + cents,
          deadline: g.deadline,
          isCompleted: completed,
          createdAt: g.createdAt,
          updatedAt: DateTime.now(),
        );
        saving = false;
        done = true;
      });

      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      Navigator.pop(context);
      snack(
        context,
        'Contribution added! 🎉 ${_peso(pesoValue)} credited to ${g.goalName}.',
      );
    } on SavingsServiceException catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, e.message);
    } on StateError {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, 'Please sign in first to record a contribution.');
    }
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Widget option(SavingsGoal o) {
    final sel = o.id == g.id;
    return Pressable(
      scale: .98,
      onTap: () => setState(() {
        g = o;
        options = false;
        final nextRem = o.remainingAmountCentavos / 100.0;
        amount.text = _fmt(nextRem < 500.0 ? nextRem : 500.0);
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: sel ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: sel ? C.softLavender : Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(
              Icons.savings_outlined,
              size: 16,
              color: sel ? C.royalPurple : C.bodyText,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                o.goalName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ts(
                  12,
                  w: sel ? FontWeight.w600 : FontWeight.w500,
                  c: sel ? C.deepPurple : C.bodyText,
                ),
              ),
            ),
            Text(
              '${(o.progressRatio * 100).round()}%',
              style: ts(
                12,
                w: sel ? FontWeight.w700 : FontWeight.w400,
                c: sel ? C.royalPurple : C.bodyText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = check;
    final v = value;
    final err = c == _Check.invalid
        ? 'Amount must be greater than ₱0'
        : (c == _Check.exceeds
              ? 'Amount cannot exceed the remaining target of ${_peso(_remainingPesos)}'
              : null);
    final label = done
        ? 'Deposited!'
        : (saving
              ? 'Depositing...'
              : (c == _Check.invalid
                    ? 'Enter valid amount'
                    : (c == _Check.exceeds
                          ? 'Exceeds Target Amount'
                          : 'Confirm & Deposit ${_peso(v!)}')));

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
                Flexible(
                  child: Text(
                    'Add Savings Contribution',
                    style: ts(18, w: FontWeight.w700, c: C.deepPurple),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: C.deepPurple),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),

            // Selected goal summary (+ switch goal)
            Box(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Dot(
                        Icons.savings_outlined,
                        key: ValueKey(g.id),
                        size: 38,
                        bg: C.lightLavender,
                        fg: C.deepPurple,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.goalName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(15, w: FontWeight.w700),
                            ),
                            Text(
                              g.isCompleted ? 'COMPLETED' : 'SAVINGS GOAL',
                              style: ts(10, w: FontWeight.w700, c: C.bodyText),
                            ),
                          ],
                        ),
                      ),
                      Pressable(
                        onTap: () => setState(() => options = !options),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: C.surfaceLow,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: C.lightLavender),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Change',
                                style: ts(
                                  12,
                                  w: FontWeight.w600,
                                  c: C.deepPurple,
                                ),
                              ),
                              AnimatedRotation(
                                turns: options ? .5 : 0,
                                duration: const Duration(milliseconds: 220),
                                child: const Icon(
                                  Icons.expand_more,
                                  size: 14,
                                  color: C.deepPurple,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: options
                        ? StreamBuilder<List<SavingsGoal>>(
                            stream: _savingsService.watchSavingsGoals(),
                            builder: (context, snapshot) {
                              final activeGoals =
                                  (snapshot.data ?? <SavingsGoal>[g])
                                      .where((goal) => !goal.isCompleted)
                                      .toList();
                              if (activeGoals.isEmpty) {
                                activeGoals.add(g);
                              }
                              return Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(top: 10),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: C.surfaceLow,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: C.lightLavender),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        4,
                                        0,
                                        4,
                                        6,
                                      ),
                                      child: Text(
                                        'Select Target Goal:',
                                        style: ts(
                                          12,
                                          w: FontWeight.w600,
                                          c: C.bodyText,
                                        ),
                                      ),
                                    ),
                                    for (final o in activeGoals) option(o),
                                  ],
                                ),
                              );
                            },
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: 12),
                  SoftBar(g.progressRatio),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: _peso(_savedPesos),
                                style: ts(11, w: FontWeight.w600),
                              ),
                              TextSpan(
                                text: ' of ${_peso(_targetPesos)} target',
                                style: ts(11, c: C.bodyText),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_peso(_remainingPesos)} remaining',
                        style: ts(11, w: FontWeight.w700, c: C.royalPurple),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Amount
            Box(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'CONTRIBUTION AMOUNT',
                        style: ts(11, w: FontWeight.w700, c: C.deepPurple),
                      ),
                      const Tag('PHP Peso'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Field(
                    '',
                    amount,
                    prefix: '₱ ',
                    hint: '0',
                    type: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    error: err,
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                    alignment: Alignment.topCenter,
                    child: c == _Check.completes
                        ? Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: C.lightLavender.withValues(alpha: .6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: C.softLavender),
                            ),
                            child: Row(
                              children: [
                                const Text(
                                  '🎉',
                                  style: TextStyle(fontSize: 16),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    "Goal completed! You'll reach 100% of your ${_peso(_targetPesos)} target!",
                                    style: ts(
                                      12,
                                      w: FontWeight.w600,
                                      c: C.deepPurple,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: valid || saving || done ? 1 : .5,
              child: PButton(
                label,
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
