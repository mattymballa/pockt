// 08.1 - Add Utang (pop-up)
import 'package:flutter/material.dart';

import '../features/utang/services/utang_service.dart';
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

void showUtangDialog(BuildContext context) =>
    showPopup(context, const UtangDialog());

class UtangDialog extends StatefulWidget {
  const UtangDialog({super.key});
  @override
  State<UtangDialog> createState() => _UtangDialogState();
}

class _UtangDialogState extends State<UtangDialog> {
  final UtangService _utangService = UtangService();
  bool lent = true; // Pina-utang (I lent) vs Inutang (I borrowed)
  final amount = TextEditingController();
  final person = TextEditingController();
  final desc = TextEditingController();
  DateTime due = _dayOnly(DateTime.now()).add(const Duration(days: 7));
  bool submitted = false, saving = false, done = false;

  double? get value => double.tryParse(amount.text.trim());

  int? get totalCentavos {
    final v = value;
    if (v == null) return null;
    return (v * 100).round();
  }

  Future<void> save() async {
    setState(() => submitted = true);
    final cents = totalCentavos;
    if (cents == null || cents <= 0 || person.text.trim().isEmpty) return;
    setState(() => saving = true);

    try {
      final personName = person.text.trim();
      final note = desc.text.trim().isEmpty
          ? (lent ? 'Pina-utang' : 'Inutang')
          : desc.text.trim();

      await _utangService.createUtang(
        personName: personName,
        transactionType: lent
            ? UtangService.typeLent
            : UtangService.typeBorrowed,
        totalAmountCentavos: cents,
        description: note,
        dueDate: due,
      );

      if (!mounted) return;
      setState(() {
        saving = false;
        done = true;
      });
      await Future.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      Navigator.pop(context);
      snack(
        context,
        '${lent ? 'Utang' : 'Inutang'} record added for $personName!',
      );
    } on UtangServiceException catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, e.message);
    } on StateError {
      if (!mounted) return;
      setState(() => saving = false);
      snack(context, 'Please sign in first to add an utang record.');
    }
  }

  @override
  void dispose() {
    amount.dispose();
    person.dispose();
    desc.dispose();
    super.dispose();
  }

  Widget side(bool isLent, IconData ic, String t, String sub) {
    final sel = lent == isLent;
    return Expanded(
      child: Pressable(
        scale: .97,
        onTap: () => setState(() => lent = isLent),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: sel ? C.royalPurple : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: sel
                ? const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(ic, size: 16, color: sel ? Colors.white : C.deepPurple),
                  const SizedBox(width: 4),
                  Text(
                    t,
                    style: ts(
                      13,
                      w: FontWeight.w700,
                      c: sel ? Colors.white : C.deepPurple,
                    ),
                  ),
                ],
              ),
              Text(sub, style: ts(10, c: sel ? Colors.white70 : C.bodyText)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cents = totalCentavos;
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
                Text(
                  'Add Utang',
                  style: ts(18, w: FontWeight.w700, c: C.deepPurple),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: C.deepPurple),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: C.toggleBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: C.lightLavender),
              ),
              child: Row(
                children: [
                  side(
                    true,
                    Icons.north_east,
                    'Pina-utang',
                    'Sisingilin (I Lent)',
                  ),
                  const SizedBox(width: 4),
                  side(
                    false,
                    Icons.call_received,
                    'Inutang',
                    'Babayaran (I Borrowed)',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Field(
              'AMOUNT',
              amount,
              prefix: '₱ ',
              hint: '0.00',
              type: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) {
                if (submitted) setState(() {});
              },
              error: submitted && (cents == null || cents <= 0)
                  ? 'Amount must be greater than ₱0'
                  : null,
            ),
            const SizedBox(height: 12),
            Field(
              'KANINO / BLOCKMATE (PERSON)',
              person,
              icon: Icons.person,
              hint: 'e.g. Ludwig Calayo',
              onChanged: (_) {
                if (submitted) setState(() {});
              },
              suffix: const Icon(Icons.contacts, color: C.chipText, size: 20),
              error: submitted && person.text.trim().isEmpty
                  ? 'Person name is required'
                  : null,
            ),
            const SizedBox(height: 12),
            Field(
              'DETAILS / DESCRIPTION',
              desc,
              icon: Icons.edit_note,
              hint: 'e.g. Group project print / Lunch',
            ),
            const SizedBox(height: 12),
            Box(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today,
                    color: C.royalPurple,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kailan Babayaran? (Target Due Date)',
                          style: ts(11, c: C.bodyText),
                        ),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            'Due: ${_fmtFull(due)}',
                            key: ValueKey(due),
                            style: ts(13, w: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final today = _dayOnly(DateTime.now());
                      final d = await showDatePicker(
                        context: context,
                        initialDate: due.isBefore(today) ? today : due,
                        firstDate: today,
                        lastDate: DateTime(2100),
                      );
                      if (d != null) setState(() => due = d);
                    },
                    child: Text(
                      'Change',
                      style: ts(12, w: FontWeight.w700, c: C.royalPurple),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PButton(
              done
                  ? 'Record Added!'
                  : (saving
                        ? 'Saving Utang...'
                        : (lent ? 'Save Utang Record' : 'Save Inutang Record')),
              done
                  ? Icons.done_all
                  : (saving ? Icons.sync : Icons.check_circle),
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
}
