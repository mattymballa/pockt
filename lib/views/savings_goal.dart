// 07 - Savings Goals (Savings tab)
import 'package:flutter/material.dart';

import '../features/savings/savings_goal.dart';
import '../features/savings/services/savings_service.dart';
import 'add_contribution.dart';
import 'add_goal.dart';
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

class SavingsTab extends StatefulWidget {
  const SavingsTab({super.key});

  @override
  State<SavingsTab> createState() => _SavingsTabState();
}

class _SavingsTabState extends State<SavingsTab> {
  final SavingsService _savingsService = SavingsService();

  static String _peso(double v) =>
      '₱${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

  List<SavingsGoal> _sortedGoals(List<SavingsGoal> goals) {
    final copy = List<SavingsGoal>.from(goals);
    copy.sort((a, b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      final aDead = a.deadline;
      final bDead = b.deadline;
      if (aDead != null && bDead != null) {
        return aDead.compareTo(bDead);
      }
      if (aDead != null) return -1;
      if (bDead != null) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return copy;
  }

  Widget _hero(List<SavingsGoal> allGoals, List<SavingsGoal> active) {
    final savedCents = allGoals.fold<int>(
      0,
      (sum, g) => sum + g.currentBalanceCentavos,
    );
    final targetCents = allGoals.fold<int>(
      0,
      (sum, g) => sum + g.targetAmountCentavos,
    );
    final remainingCents = (targetCents - savedCents) > 0
        ? (targetCents - savedCents)
        : 0;

    final saved = savedCents / 100.0;
    final target = targetCents / 100.0;
    final remaining = remainingCents / 100.0;
    final pct = targetCents <= 0
        ? 0.0
        : (savedCents / targetCents).clamp(0.0, 1.0);

    return deepCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: Colors.white12,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.savings,
                  size: 18,
                  color: C.brightLavender,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Total Ipon Accumulated',
                style: ts(12, w: FontWeight.w600, c: C.lightLavender),
              ),
              const Spacer(),
              Tag(
                '${active.length} Active Goals',
                bg: Colors.white24,
                fg: Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              CountUp(
                saved,
                style: ts(24, w: FontWeight.w700, c: Colors.white),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'of ${_peso(target)} target',
                  overflow: TextOverflow.ellipsis,
                  style: ts(12, c: C.lightLavender),
                ),
              ),
              Text(
                '${(pct * 100).toStringAsFixed(1)}%',
                style: ts(12, w: FontWeight.w700, c: C.brightLavender),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedBar(pct),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '${allGoals.where((g) => g.isCompleted).length} completed',
                  overflow: TextOverflow.ellipsis,
                  style: ts(11, w: FontWeight.w600, c: C.lightLavender),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${_peso(remaining)} to hit all targets',
                  overflow: TextOverflow.ellipsis,
                  style: ts(11, w: FontWeight.w600, c: C.lightLavender),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SavingsGoal>>(
      stream: _savingsService.watchSavingsGoals(),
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
                      'Could not load savings goals',
                      style: ts(16, w: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Please check your sign-in status or connection and try again.',
                      textAlign: TextAlign.center,
                      style: ts(12, c: C.bodyText),
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        final allGoals = snapshot.data ?? <SavingsGoal>[];
        final activeGoals = allGoals
            .where((g) => !g.isCompleted)
            .toList(growable: false);
        final goals = _sortedGoals(allGoals);

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FadeSlide(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'IPON & TARGETS',
                        style: ts(11, w: FontWeight.w700, c: C.royalPurple),
                      ),
                      Text(
                        'Savings Goals',
                        style: ts(22, w: FontWeight.w700, c: C.deepPurple),
                      ),
                    ],
                  ),
                  Pressable(
                    onTap: () => showGoalDialog(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: C.royalPurple,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.add, size: 16, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            'New Goal',
                            style: ts(12, w: FontWeight.w600, c: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FadeSlide(delayMs: 80, child: _hero(allGoals, activeGoals)),
            FadeSlide(delayMs: 160, child: sectionLabel('Your Dream Stashes')),
            if (snapshot.connectionState == ConnectionState.waiting &&
                allGoals.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (goals.isEmpty)
              FadeSlide(
                delayMs: 200,
                child: Box(
                  child: Column(
                    children: [
                      const Dot(
                        Icons.savings,
                        size: 48,
                        bg: C.lightLavender,
                        fg: C.royalPurple,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No savings goals yet',
                        style: ts(16, w: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Create a goal and start building your ipon.',
                        textAlign: TextAlign.center,
                        style: ts(12, c: C.bodyText),
                      ),
                    ],
                  ),
                ),
              ),
            for (int i = 0; i < goals.length; i++)
              FadeSlide(
                key: ValueKey(goals[i].id),
                delayMs: 200 + i * 60,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GoalCard(goals[i], service: _savingsService),
                ),
              ),
            const SizedBox(height: 6),
            PButton(
              'Add New Savings Goal',
              Icons.add_task,
              () => showGoalDialog(context),
            ),
          ],
        );
      },
    );
  }
}

class GoalCard extends StatelessWidget {
  final SavingsGoal g;
  final SavingsService service;

  GoalCard(this.g, {super.key, SavingsService? service})
    : service = service ?? SavingsService();

  static String _peso(double v) =>
      '₱${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

  Future<void> _confirmDelete(BuildContext context) async {
    try {
      await service.deleteSavingsGoal(g.id);
      if (context.mounted) {
        snack(context, 'Deleted "${g.goalName}"');
      }
    } on SavingsServiceException catch (e) {
      if (context.mounted) {
        snack(context, e.message);
      }
    } on StateError {
      if (context.mounted) {
        snack(context, 'Please sign in first to delete a goal.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final savedPesos = g.currentBalanceCentavos / 100.0;
    final targetPesos = g.targetAmountCentavos / 100.0;
    final remainingPesos = g.remainingAmountCentavos / 100.0;

    String sub;
    Color subColor = C.bodyText;
    if (g.isCompleted) {
      final dateLabel = g.updatedAt ?? g.deadline ?? g.createdAt;
      sub = 'Completed on ${_fmtFull(dateLabel)}';
    } else if (g.deadline == null) {
      sub = 'No deadline set';
    } else {
      final daysLeft = _dayOnly(
        g.deadline!,
      ).difference(_dayOnly(DateTime.now())).inDays;
      if (daysLeft < 0) {
        sub = 'Overdue by ${-daysLeft} days';
        subColor = C.error;
      } else {
        final soon = daysLeft <= 30;
        sub = '$daysLeft days left${soon ? '!' : ''}';
        if (soon) subColor = C.error;
      }
    }

    return Box(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Dot(
                Icons.savings,
                size: 48,
                bg: C.lightLavender,
                fg: C.deepPurple,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            g.goalName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ts(16, w: FontWeight.w700),
                          ),
                        ),
                        if (g.isCompleted) ...[
                          const SizedBox(width: 8),
                          const Tag('✓ Completed'),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      style: ts(11, w: FontWeight.w600, c: subColor),
                    ),
                  ],
                ),
              ),
              if (!g.isCompleted)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit, size: 18, color: C.bodyText),
                  onPressed: () => showGoalDialog(context, edit: g),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete, size: 18, color: C.bodyText),
                onPressed: () => _confirmDelete(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: C.surfaceLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.lightLavender),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: _peso(savedPesos),
                              style: ts(
                                17,
                                w: FontWeight.w700,
                                c: C.deepPurple,
                              ),
                            ),
                            TextSpan(
                              text: ' / ${_peso(targetPesos)}',
                              style: ts(12, c: C.bodyText),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      '${(g.progressRatio * 100).round()}%',
                      style: ts(12, w: FontWeight.w700, c: C.royalPurple),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SoftBar(g.progressRatio),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        g.deadline != null
                            ? 'Target: ${_fmtFull(g.deadline!)}'
                            : 'Flexible timeline',
                        style: ts(11, w: FontWeight.w600, c: C.bodyText),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_peso(remainingPesos)} remaining',
                      style: ts(11, w: FontWeight.w600, c: C.deepPurple),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!g.isCompleted) ...[
            const SizedBox(height: 12),
            PButton(
              'Add Savings',
              Icons.add_circle,
              () => showContributionDialog(context, g),
            ),
          ],
        ],
      ),
    );
  }
}
