// 07.2 - Add Savings Contribution (pop-up)
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';

void showContributionDialog(BuildContext context, Goal goal) => showPopup(context, ContributionDialog(initial: goal));

enum _Check { invalid, exceeds, completes, ok }

class ContributionDialog extends StatefulWidget {
  final Goal initial;
  const ContributionDialog({super.key, required this.initial});
  @override
  State<ContributionDialog> createState() => _ContributionDialogState();
}

class _ContributionDialogState extends State<ContributionDialog> {
  late Goal g = widget.initial;
  late final amount = TextEditingController(text: _fmt(g.remaining < 500.0 ? g.remaining : 500.0));
  bool options = false, saving = false, done = false;

  static String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  double? get value => double.tryParse(amount.text.trim());

  _Check get check {
    final v = value;
    if (v == null || v <= 0) return _Check.invalid;
    if (v > g.remaining + .005) return _Check.exceeds;
    if ((v - g.remaining).abs() <= .005) return _Check.completes;
    return _Check.ok;
  }

  bool get valid => check == _Check.ok || check == _Check.completes;

  Future<void> save() async {
    if (!valid || saving || done) return;
    final v = value!;
    setState(() => saving = true);

    // TODO(BACKEND): record the deposit on the server (goal id, amount, timestamp) and only
    // update the UI from the server's response. Enforce "cannot exceed remaining" server-side too.
    await Future.delayed(const Duration(milliseconds: 500)); // fake network delay

    g.saved += v;
    g.deposits.add(Deposit(v, DateTime.now()));
    if (g.done && g.completedOn == null) g.completedOn = DateTime.now();
    data.update();
    if (!mounted) return;
    setState(() {
      saving = false;
      done = true;
    });
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    Navigator.pop(context);
    snack(context, 'Contribution added! 🎉 ${peso(v)} credited to ${g.name}.');
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Widget option(Goal o) {
    final sel = identical(o, g);
    return Pressable(
      scale: .98,
      onTap: () => setState(() {
        g = o;
        options = false;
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
        child: Row(children: [
          Icon(o.icon, size: 16, color: sel ? C.royalPurple : C.bodyText),
          const SizedBox(width: 8),
          Expanded(child: Text(o.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, w: sel ? FontWeight.w600 : FontWeight.w500, c: sel ? C.deepPurple : C.bodyText))),
          Text('${(o.pct * 100).round()}%', style: ts(12, w: sel ? FontWeight.w700 : FontWeight.w400, c: sel ? C.royalPurple : C.bodyText)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = check;
    final v = value;
    final err = c == _Check.invalid
        ? 'Amount must be greater than ₱0'
        : (c == _Check.exceeds ? 'Amount cannot exceed the remaining target of ${peso(g.remaining)}' : null);
    final label = done
        ? 'Deposited!'
        : (saving
            ? 'Depositing...'
            : (c == _Check.invalid ? 'Enter valid amount' : (c == _Check.exceeds ? 'Exceeds Target Amount' : 'Confirm & Deposit ${peso(v!)}')));

    return Dialog(
      backgroundColor: C.background,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(child: Text('Add Savings Contribution', style: ts(18, w: FontWeight.w700, c: C.deepPurple))),
            IconButton(icon: const Icon(Icons.close, color: C.deepPurple), onPressed: () => Navigator.pop(context)),
          ]),

          // Selected goal summary (+ switch goal)
          Box(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                  child: Dot(g.icon, key: ValueKey(g.icon), size: 38, bg: C.lightLavender, fg: C.deepPurple),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w700)),
                    Text(g.category.toUpperCase(), style: ts(10, w: FontWeight.w700, c: C.bodyText)),
                  ]),
                ),
                Pressable(
                  onTap: () => setState(() => options = !options),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: C.surfaceLow, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.lightLavender)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Change', style: ts(12, w: FontWeight.w600, c: C.deepPurple)),
                      AnimatedRotation(
                        turns: options ? .5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: const Icon(Icons.expand_more, size: 14, color: C.deepPurple),
                      ),
                    ]),
                  ),
                ),
              ]),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: options
                    ? Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: C.surfaceLow, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.lightLavender)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 6), child: Text('Select Target Goal:', style: ts(12, w: FontWeight.w600, c: C.bodyText))),
                          for (final o in data.activeGoals) option(o),
                        ]),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              const SizedBox(height: 12),
              SoftBar(g.pct),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Flexible(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: peso(g.saved), style: ts(11, w: FontWeight.w600)),
                    TextSpan(text: ' of ${peso(g.target)} target', style: ts(11, c: C.bodyText)),
                  ])),
                ),
                const SizedBox(width: 8),
                Text('${peso(g.remaining)} remaining', style: ts(11, w: FontWeight.w700, c: C.royalPurple)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),

          // Amount
          Box(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('CONTRIBUTION AMOUNT', style: ts(11, w: FontWeight.w700, c: C.deepPurple)),
                const Tag('PHP Peso'),
              ]),
              const SizedBox(height: 10),
              Field('', amount,
                  prefix: '₱ ',
                  hint: '0',
                  type: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  error: err),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: c == _Check.completes
                    ? Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: C.lightLavender.withOpacity(.6), borderRadius: BorderRadius.circular(12), border: Border.all(color: C.softLavender)),
                        child: Row(children: [
                          const Text('🎉', style: TextStyle(fontSize: 16)),
                          const SizedBox(width: 8),
                          Expanded(child: Text("Goal completed! You'll reach 100% of your ${peso(g.target)} target!", style: ts(12, w: FontWeight.w600, c: C.deepPurple))),
                        ]),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: valid || saving || done ? 1 : .5,
            child: PButton(label, done ? Icons.done_all : (saving ? Icons.sync : Icons.check_circle), save),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel', style: ts(13, w: FontWeight.w600, c: C.bodyText))),
        ]),
      ),
    );
  }
}
