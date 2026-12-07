// 07 - Savings Goals (Savings tab)
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';
import 'add_goal.dart';
import 'add_contribution.dart';

class SavingsTab extends StatelessWidget {
  const SavingsTab({super.key});

  Widget hero(List<Goal> active) {
    final saved = data.goalsSaved, target = data.goalsTarget;
    final pct = target <= 0 ? 0.0 : (saved / target).clamp(0.0, 1.0).toDouble();
    return deepCard(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(color: Colors.white12, shape: BoxShape.circle),
            child: const Icon(Icons.savings, size: 18, color: C.brightLavender),
          ),
          const SizedBox(width: 8),
          Text('Total Ipon Accumulated', style: ts(12, w: FontWeight.w600, c: C.lightLavender)),
          const Spacer(),
          Tag('${active.length} Active Goals', bg: Colors.white24, fg: Colors.white),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          CountUp(saved, style: ts(24, w: FontWeight.w700, c: Colors.white)),
          const SizedBox(width: 6),
          Expanded(
              child: Text('of ${peso(target)} target', overflow: TextOverflow.ellipsis, style: ts(12, c: C.lightLavender))),
          Text('${(pct * 100).toStringAsFixed(1)}%', style: ts(12, w: FontWeight.w700, c: C.brightLavender)),
        ]),
        const SizedBox(height: 12),
        AnimatedBar(pct),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.trending_up, size: 14, color: C.brightLavender),
              const SizedBox(width: 4),
              Flexible(
                  child: Text('+${peso(data.savedThisWeek)} this week',
                      overflow: TextOverflow.ellipsis, style: ts(11, w: FontWeight.w600, c: C.lightLavender))),
            ]),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text('${peso(target - saved)} to hit all targets',
                overflow: TextOverflow.ellipsis, style: ts(11, w: FontWeight.w600, c: C.lightLavender)),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: data,
        builder: (context, _) {
          final goals = data.sortedGoals;
          return ListView(padding: const EdgeInsets.all(16), children: [
            FadeSlide(
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('IPON & TARGETS', style: ts(11, w: FontWeight.w700, c: C.royalPurple)),
                  Text('Savings Goals', style: ts(22, w: FontWeight.w700, c: C.deepPurple)),
                ]),
                Pressable(
                  onTap: () => showGoalDialog(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: C.royalPurple, borderRadius: BorderRadius.circular(30)),
                    child: Row(children: [
                      const Icon(Icons.add, size: 16, color: Colors.white),
                      const SizedBox(width: 4),
                      Text('New Goal', style: ts(12, w: FontWeight.w600, c: Colors.white)),
                    ]),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            FadeSlide(delayMs: 80, child: hero(data.activeGoals)),
            FadeSlide(delayMs: 160, child: sectionLabel('Your Dream Stashes')),
            if (goals.isEmpty)
              FadeSlide(
                delayMs: 200,
                child: Box(
                  child: Column(children: [
                    const Dot(Icons.savings, size: 48, bg: C.lightLavender, fg: C.royalPurple),
                    const SizedBox(height: 12),
                    Text('No savings goals yet', style: ts(16, w: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Create a goal and start building your ipon.', textAlign: TextAlign.center, style: ts(12, c: C.bodyText)),
                  ]),
                ),
              ),
            for (int i = 0; i < goals.length; i++)
              FadeSlide(
                key: ObjectKey(goals[i]),
                delayMs: 200 + i * 60,
                child: Padding(padding: const EdgeInsets.only(bottom: 12), child: GoalCard(goals[i])),
              ),
            const SizedBox(height: 6),
            PButton('Add New Savings Goal', Icons.add_task, () => showGoalDialog(context)),
          ]);
        },
      );
}

class GoalCard extends StatelessWidget {
  final Goal g;
  const GoalCard(this.g, {super.key});

  @override
  Widget build(BuildContext context) {
    String sub;
    Color subColor = C.bodyText;
    if (g.done) {
      sub = 'Completed on ${fmtFull(g.completedOn ?? g.due)}';
    } else if (g.daysLeft < 0) {
      sub = 'Overdue by ${-g.daysLeft} days';
      subColor = C.error;
    } else {
      final soon = g.daysLeft <= 30;
      sub = '${g.daysLeft} days left${soon ? '!' : ''}';
      if (soon) subColor = C.error;
    }

    return Box(
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Dot(g.icon, size: 48, bg: C.lightLavender, fg: C.deepPurple),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w700))),
                if (g.done) ...[const SizedBox(width: 8), const Tag('✓ Completed')],
              ]),
              const SizedBox(height: 2),
              Text(sub, style: ts(11, w: FontWeight.w600, c: subColor)),
            ]),
          ),
          if (!g.done)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit, size: 18, color: C.bodyText),
              onPressed: () => showGoalDialog(context, edit: g),
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete, size: 18, color: C.bodyText),
            onPressed: () {
              // TODO(BACKEND): delete the goal on the server first, then remove it locally.
              data.goals.remove(g);
              data.update();
              snack(context, 'Deleted "${g.name}"');
            },
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: C.surfaceLow, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.lightLavender)),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Flexible(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: peso(g.saved), style: ts(17, w: FontWeight.w700, c: C.deepPurple)),
                  TextSpan(text: ' / ${peso(g.target)}', style: ts(12, c: C.bodyText)),
                ])),
              ),
              Text('${(g.pct * 100).round()}%', style: ts(12, w: FontWeight.w700, c: C.royalPurple)),
            ]),
            const SizedBox(height: 8),
            SoftBar(g.pct),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(child: Text('Target: ${fmtFull(g.due)}', style: ts(11, w: FontWeight.w600, c: C.bodyText))),
              const SizedBox(width: 8),
              Text('${peso(g.remaining)} remaining', style: ts(11, w: FontWeight.w600, c: C.deepPurple)),
            ]),
          ]),
        ),
        if (!g.done) ...[
          const SizedBox(height: 12),
          PButton('Add Savings', Icons.add_circle, () => showContributionDialog(context, g)),
        ],
      ]),
    );
  }
}