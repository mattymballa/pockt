// 05 - Allowance Setup
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';

class AllowanceScreen extends StatefulWidget {
  const AllowanceScreen({super.key});
  @override
  State<AllowanceScreen> createState() => _AllowanceScreenState();
}

class _AllowanceScreenState extends State<AllowanceScreen> {
  final amount = TextEditingController(
    text: data.allowance > 0 ? data.allowance.toStringAsFixed(0) : '',
  );
  DateTime start = data.start, next = data.next;
  bool error = false;

  double get v => double.tryParse(amount.text.trim()) ?? 0;

  Future<void> pick(bool isStart) async {
    final d = await showDatePicker(
      context: context,
      initialDate: isStart ? start : next,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => isStart ? start = d : next = d);
  }

  Widget dateBox(String t, DateTime d, bool isStart) => Expanded(
    child: Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.toUpperCase(),
            style: ts(11, w: FontWeight.w700, c: C.deepPurple),
          ),
          const SizedBox(height: 8),
          Pressable(
            onTap: () => pick(isStart),
            child: Container(
              height: 48,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: C.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: C.lightLavender),
              ),
              child: Text(
                '${fmtDate(d)}, ${d.year}',
                style: ts(13, w: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  void save() {
    if (v <= 0 || v > 999999) {
      setState(() => error = true);
      return;
    }
    // TODO(BACKEND): save allowance + schedule to the user's profile, e.g.
    //   await api.saveAllowance(amount: v, start: start, next: next);
    data.allowance = v;
    data.start = start;
    data.next = next;
    data.update();
    Navigator.pop(context);
    snack(context, 'Allowance saved successfully!');
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leadingWidth: 56,
      leading: const Center(child: RoundBack()),
      title: Column(
        children: [
          Text(
            'Allowance Setup',
            style: ts(18, w: FontWeight.w700, c: C.deepPurple),
          ),
          Text('Edit Allowance & Schedule', style: ts(11, c: C.bodyText)),
        ],
      ),
      centerTitle: true,
      actions: const [SizedBox(width: 56)],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlide(
          child: Box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'TOTAL ALLOWANCE (BAON)',
                      style: ts(11, w: FontWeight.w700, c: C.deepPurple),
                    ),
                    const Tag('PHP (₱)'),
                  ],
                ),
                const SizedBox(height: 10),
                Field(
                  '',
                  amount,
                  prefix: '₱ ',
                  hint: '0.00',
                  type: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() => error = false),
                  error: error
                      ? 'Allowance must be greater than ₱0 and at most ₱999,999.'
                      : null,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FadeSlide(
          delayMs: 80,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              dateBox('Start Date', start, true),
              const SizedBox(width: 8),
              dateBox('Next Allowance Date', next, false),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FadeSlide(
          delayMs: 160,
          child: deepCard(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'SUGGESTED DAILY LIMIT',
                      style: ts(11, w: FontWeight.w700, c: C.softLavender),
                    ),
                    const Icon(Icons.bolt, color: C.brightLavender, size: 18),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    CountUp(
                      v / kDays,
                      style: ts(28, w: FontWeight.w800, c: Colors.white),
                    ),
                    const SizedBox(width: 6),
                    Text('/ day', style: ts(12, c: C.lightLavender)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Allowance ÷ days remaining ($kDays days left)',
                  style: ts(12, c: C.lightLavender),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        FadeSlide(
          delayMs: 240,
          child: PButton('Save Allowance', Icons.check_circle, save),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: ts(14, w: FontWeight.w600, c: C.deepPurple),
          ),
        ),
      ],
    ),
  );
}
