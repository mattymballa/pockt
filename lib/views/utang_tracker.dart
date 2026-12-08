// 08 - Utang Tracker (Utang tab)
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';
import 'add_utang.dart';
import 'record_payment.dart';

enum _F { all, borrowed, lent }

/// Colors / label for each utang status (shared with the Record Payment pop-up).
class UtangStyle {
  final String label;
  final IconData icon;
  final Color text, bg;
  const UtangStyle(this.label, this.icon, this.text, this.bg);

  static UtangStyle of(UtangStatus s) {
    switch (s) {
      case UtangStatus.overdue:
        return const UtangStyle('Overdue', Icons.event_busy, C.error, C.errorBg);
      case UtangStatus.pending:
        return const UtangStyle('Pending', Icons.event, C.pendingText, C.pendingBg);
      case UtangStatus.paid:
        return const UtangStyle('Paid', Icons.check_circle, C.paidText, C.paidBg);
    }
  }

  /// Color of the due-date line (a bit stronger than the chip text).
  static Color dueColor(UtangStatus s) =>
      s == UtangStatus.overdue ? C.error : (s == UtangStatus.paid ? C.paidIcon : C.pendingIcon);
}

class UtangTab extends StatefulWidget {
  const UtangTab({super.key});
  @override
  State<UtangTab> createState() => _UtangTabState();
}

class _UtangTabState extends State<UtangTab> {
  _F f = _F.all;
  static const labels = {_F.all: 'All', _F.borrowed: 'Borrowed', _F.lent: 'Lent'};

  Widget summary(String label, double amount, int count) => Expanded(
        child: Box(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: ts(12, w: FontWeight.w500, c: C.mutedPurple)),
            const SizedBox(height: 8),
            CountUp(amount, style: ts(22, w: FontWeight.w800, c: C.royalPurple)),
            const SizedBox(height: 2),
            Text('$count active record${count == 1 ? '' : 's'}', style: ts(12, w: FontWeight.w500, c: C.mutedPurple)),
          ]),
        ),
      );

  Widget segmented() => Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: C.segmentBg, borderRadius: BorderRadius.circular(30)),
        child: LayoutBuilder(builder: (_, c) {
          final w = c.maxWidth / 3;
          return Stack(children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              left: w * f.index,
              width: w,
              top: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: C.royalPurple,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 3, offset: Offset(0, 1))],
                ),
              ),
            ),
            Row(children: [
              for (final x in _F.values)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => f = x),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: ts(14, w: f == x ? FontWeight.w600 : FontWeight.w500, c: f == x ? Colors.white : C.bodyText),
                        child: Text(labels[x]!),
                      ),
                    ),
                  ),
                ),
            ]),
          ]);
        }),
      );

  Widget card(BuildContext context, Utang u) {
    final st = UtangStyle.of(u.status);
    return Pressable(
      scale: .98,
      onTap: () => showUtangDetails(context, u),
      child: Box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Initials(u.initials),
            const SizedBox(width: 12),
            Expanded(child: Text(u.person, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w600))),
            Text(peso(u.balance), style: ts(17, w: FontWeight.w700, c: C.royalPurple)),
            const Icon(Icons.chevron_right, size: 18, color: C.mutedPurple),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Tag(u.lent ? 'Lent' : 'Borrowed', bg: C.chipBg, fg: C.chipText),
            const SizedBox(width: 8),
            Expanded(child: Text(u.note, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, c: C.mutedPurple))),
          ]),
          if (u.paid > 0) ...[
            const SizedBox(height: 8),
            Text('Original: ${peso(u.original)} • Paid: ${peso(u.paid)}', style: ts(12, c: C.mutedPurple)),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: C.background, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.lightLavender)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(st.icon, size: 16, color: UtangStyle.dueColor(u.status)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(u.isPaid ? 'Settled ${fmtFull(u.settledOn ?? u.due)}' : 'Due ${fmtFull(u.due)}',
                        overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w600, c: UtangStyle.dueColor(u.status))),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Tag(st.label, bg: st.bg, fg: st.text),
            ]),
          ),
          if (!u.isPaid) ...[
            const SizedBox(height: 12),
            PButton('Record Payment', Icons.payments, () => showPaymentDialog(context, u)),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: data,
        builder: (context, _) {
          final all = data.utang;
          final list = all.where((u) => f == _F.all || (f == _F.lent) == u.lent).toList()
            ..sort((a, b) => a.isPaid != b.isPaid ? (a.isPaid ? 1 : -1) : a.due.compareTo(b.due));
          final borrowed = data.activeUtang.where((u) => !u.lent).length;
          final lent = data.activeUtang.where((u) => u.lent).length;

          return ListView(padding: const EdgeInsets.all(16), children: [
            FadeSlide(
              child: Row(children: [
                summary('Borrowed', data.toPay, borrowed),
                const SizedBox(width: 12),
                summary('Lent', data.toCollect, lent),
              ]),
            ),
            const SizedBox(height: 16),
            FadeSlide(delayMs: 80, child: segmented()),
            const SizedBox(height: 16),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Column(children: [
                        const Dot(Icons.handshake, size: 64, bg: C.lightLavender, fg: C.royalPurple),
                        const SizedBox(height: 12),
                        Text('No utang records yet', style: ts(15, w: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text('Keep track of money borrowed or lent with ease.', textAlign: TextAlign.center, style: ts(12, c: C.mutedPurple)),
                      ]),
                    )
                  : Column(children: [
                      for (int i = 0; i < list.length; i++)
                        FadeSlide(
                          key: ObjectKey(list[i]),
                          delayMs: 120 + i * 60,
                          child: Padding(padding: const EdgeInsets.only(bottom: 14), child: card(context, list[i])),
                        ),
                    ]),
            ),
            const SizedBox(height: 4),
            PButton('Add Utang', Icons.add, () => showUtangDialog(context)),
          ]);
        },
      );
}

/// Bottom sheet with the full breakdown of one utang record.
void showUtangDetails(BuildContext context, Utang u) {
  Widget row(String l, String v, {Color? c, bool bold = false}) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(l, style: ts(13, c: C.bodyText)),
        const SizedBox(width: 12),
        Flexible(child: Text(v, textAlign: TextAlign.right, style: ts(13, w: bold ? FontWeight.w700 : FontWeight.w600, c: c ?? C.midnightPurple))),
      ]);

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: C.midnightPurple.withOpacity(.6),
    builder: (sheet) => Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 48, height: 6, decoration: BoxDecoration(color: C.lightLavender, borderRadius: BorderRadius.circular(8))),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('UTANG DETAILS', style: ts(11, w: FontWeight.w700, c: C.royalPurple)),
                Text(u.person, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(19, w: FontWeight.w700)),
              ]),
            ),
            IconButton(icon: const Icon(Icons.close, color: C.deepPurple), onPressed: () => Navigator.pop(sheet)),
          ]),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: C.background, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.lightLavender)),
            child: Column(children: [
              row('Type', u.lent ? 'Pina-utang (You Lent)' : 'Inutang (You Borrowed)'),
              const SizedBox(height: 10),
              row('Purpose / Note', u.note),
              const SizedBox(height: 10),
              row('Original Amount', peso(u.original), bold: true),
              const SizedBox(height: 10),
              row('Amount Paid', peso(u.paid), bold: true, c: C.paidIcon),
              const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: C.lightLavender)),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Remaining Balance', style: ts(13, w: FontWeight.w600, c: C.bodyText)),
                Text(peso(u.balance), style: ts(16, w: FontWeight.w800, c: C.royalPurple)),
              ]),
              const SizedBox(height: 10),
              row(u.isPaid ? 'Settled On' : 'Due Date', fmtFull(u.isPaid ? (u.settledOn ?? u.due) : u.due)),
              if (u.payments.isNotEmpty) ...[
                const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: C.lightLavender)),
                Align(alignment: Alignment.centerLeft, child: Text('PAYMENT HISTORY', style: ts(11, w: FontWeight.w700, c: C.bodyText))),
                const SizedBox(height: 8),
                for (final p in u.payments.reversed)
                  Padding(padding: const EdgeInsets.only(bottom: 6), child: row(fmtFull(p.at), peso(p.amount), c: C.paidIcon)),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          if (!u.isPaid)
            PButton('Record Payment', Icons.payments, () {
              Navigator.pop(sheet);
              showPaymentDialog(context, u);
            }),
          TextButton(
            onPressed: () {
              // TODO(BACKEND): delete the record on the server first, then remove it locally.
              data.utang.remove(u);
              data.update();
              Navigator.pop(sheet);
            },
            child: Text('Delete Record', style: ts(13, w: FontWeight.w600, c: C.error)),
          ),
        ]),
      ),
    ),
  );
}
