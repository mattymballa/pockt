// 9 - Subscription Tracker
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';
import 'add_subscription.dart';

class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key});
  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  bool dueOnly = false;

  Widget chip(String t, IconData ic, bool sel, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Pressable(
          onTap: f,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: sel ? C.royalPurple : C.lightLavender, borderRadius: BorderRadius.circular(30)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(ic, size: 16, color: sel ? Colors.white : C.deepPurple),
              const SizedBox(width: 6),
              Text(t, style: ts(12, w: FontWeight.w600, c: sel ? Colors.white : C.deepPurple)),
            ]),
          ),
        ),
      );

  Widget card(Sub s) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Box(
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w700)),
                  Text(s.cycle, style: ts(12, c: C.bodyText)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(peso(s.amount), style: ts(14, w: FontWeight.w700, c: C.deepPurple)),
                Text(s.unit, style: ts(11, c: C.bodyText)),
              ]),
            ]),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(children: [
                const Icon(Icons.calendar_today, size: 15, color: C.bodyText),
                const SizedBox(width: 6),
                Text('Due ${fmtDate(s.due)}', style: ts(12, c: C.bodyText)),
              ]),
              s.paid
                  ? const Tag('Paid', bg: C.paidBg, fg: C.paidText)
                  : (s.dueSoon ? const Tag('Due Soon', bg: C.pendingBg, fg: C.pendingText) : const Tag('Upcoming', bg: C.surfaceLow)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Pressable(
                  onTap: () {
                    // TODO(BACKEND): mark this bill as paid (and optionally log it as an expense).
                    s.paid = !s.paid;
                    data.update();
                    snack(context, s.paid ? 'Paid ${s.name}! Safe daily spend updated.' : 'Unmarked ${s.name}.');
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 36,
                    decoration: BoxDecoration(color: s.paid ? C.royalPurple : C.lightLavender, borderRadius: BorderRadius.circular(10)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(s.paid ? Icons.done_all : Icons.check_circle, size: 16, color: s.paid ? Colors.white : C.deepPurple),
                      const SizedBox(width: 6),
                      Text(s.paid ? 'Settled' : 'Mark as Paid', style: ts(12, w: FontWeight.w600, c: s.paid ? Colors.white : C.deepPurple)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: C.deepPurple),
                onSelected: (v) {
                  if (v == 'edit') {
                    showSubDialog(context, edit: s);
                  } else {
                    // TODO(BACKEND): cancel/delete the subscription on the server first.
                    data.subs.remove(s);
                    data.update();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text('Edit', style: ts(13))),
                  PopupMenuItem(value: 'cancel', child: Text('Cancel Sub', style: ts(13, c: C.error))),
                ],
              ),
            ]),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leadingWidth: 56,
          leading: const Center(child: RoundBack()),
          title: Text('Subscriptions', style: ts(18, w: FontWeight.w700, c: C.deepPurple)),
        ),
        body: ListenableBuilder(
          listenable: data,
          builder: (context, _) {
            final all = data.subs;
            final shown = dueOnly ? all.where((s) => s.dueSoon).toList() : all;
            final total = all.fold(0.0, (t, s) => t + s.monthly);
            final unpaid = all.where((s) => !s.paid).toList()..sort((a, b) => a.due.compareTo(b.due));
            return ListView(padding: const EdgeInsets.all(16), children: [
              FadeSlide(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.event_repeat, color: C.royalPurple, size: 18),
                    const SizedBox(width: 6),
                    Text('RECURRING COMMITMENTS', style: ts(12, w: FontWeight.w700, c: C.royalPurple)),
                  ]),
                  Text('Never get surprised by auto-debits', style: ts(14, c: C.bodyText)),
                ]),
              ),
              const SizedBox(height: 12),
              FadeSlide(
                delayMs: 80,
                child: deepCard(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text('UPCOMING SUBSCRIPTION BILLS', style: ts(11, w: FontWeight.w700, c: C.lightLavender))),
                    const SizedBox(width: 8),
                    Tag('${all.length} Active', bg: Colors.white24, fg: Colors.white),
                  ]),
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    CountUp(total, style: ts(32, w: FontWeight.w700, c: Colors.white)),
                    const SizedBox(width: 6),
                    Text('per month', style: ts(14, c: C.lightLavender)),
                  ]),
                  if (unpaid.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        const Dot(Icons.notifications_active, size: 32, bg: C.surfaceLow, fg: C.royalPurple),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Next upcoming bill', style: ts(11, c: C.bodyText)),
                            Text('${unpaid.first.name} • ${peso(unpaid.first.amount)}',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w700, c: C.deepPurple)),
                          ]),
                        ),
                        Tag('Due ${fmtDate(unpaid.first.due)}'),
                      ]),
                    ),
                  ],
                ])),
              ),
              const SizedBox(height: 16),
              Row(children: [
                chip('All (${all.length})', Icons.apps, !dueOnly, () => setState(() => dueOnly = false)),
                chip('Due Soon (${all.where((s) => s.dueSoon).length})', Icons.schedule, dueOnly, () => setState(() => dueOnly = true)),
              ]),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Active Subscriptions', style: ts(16, w: FontWeight.w600, c: C.deepPurple)),
                Text('${shown.length} tracked', style: ts(12, c: C.bodyText)),
              ]),
              const SizedBox(height: 10),
              for (int i = 0; i < shown.length; i++)
                FadeSlide(key: ObjectKey(shown[i]), delayMs: 120 + i * 60, child: card(shown[i])),
              const SizedBox(height: 6),
              PButton('Add New Subscription', Icons.add, () => showSubDialog(context)),
            ]);
          },
        ),
      );
}
