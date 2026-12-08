// 08 - Utang Tracker (Utang tab)
import 'package:flutter/material.dart';

import '../features/utang/utang_record.dart';
import '../features/utang/services/utang_service.dart';
import '../features/utang/utang_payment.dart';
import 'add_utang.dart';
import 'record_payment.dart';
import 'theme.dart';
import 'widgets.dart';

enum _F { all, borrowed, lent }

enum UtangVisualStatus { overdue, pending, paid }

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

String _peso(double v) =>
    '₱${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

UtangVisualStatus visualStatusOf(UtangRecord u) {
  if (u.isSettled) return UtangVisualStatus.paid;
  final due = u.dueDate;
  if (due != null && _dayOnly(due).isBefore(_dayOnly(DateTime.now()))) {
    return UtangVisualStatus.overdue;
  }
  return UtangVisualStatus.pending;
}

String initialsOf(String personName) {
  final parts = personName
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

/// Colors / label for each utang status (shared with the Record Payment pop-up).
class UtangStyle {
  final String label;
  final IconData icon;
  final Color text, bg;
  const UtangStyle(this.label, this.icon, this.text, this.bg);

  static UtangStyle of(UtangVisualStatus s) {
    switch (s) {
      case UtangVisualStatus.overdue:
        return const UtangStyle(
          'Overdue',
          Icons.event_busy,
          C.error,
          C.errorBg,
        );
      case UtangVisualStatus.pending:
        return const UtangStyle(
          'Pending',
          Icons.event,
          C.pendingText,
          C.pendingBg,
        );
      case UtangVisualStatus.paid:
        return const UtangStyle(
          'Paid',
          Icons.check_circle,
          C.paidText,
          C.paidBg,
        );
    }
  }

  /// Color of the due-date line (a bit stronger than the chip text).
  static Color dueColor(UtangVisualStatus s) => s == UtangVisualStatus.overdue
      ? C.error
      : (s == UtangVisualStatus.paid ? C.paidIcon : C.pendingIcon);
}

class UtangTab extends StatefulWidget {
  const UtangTab({super.key});
  @override
  State<UtangTab> createState() => _UtangTabState();
}

class _UtangTabState extends State<UtangTab> {
  final UtangService _utangService = UtangService();
  _F f = _F.all;
  static const labels = {
    _F.all: 'All',
    _F.borrowed: 'Borrowed',
    _F.lent: 'Lent',
  };

  Widget summary(String label, double amount, int count) => Expanded(
    child: Box(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: ts(12, w: FontWeight.w500, c: C.mutedPurple),
          ),
          const SizedBox(height: 8),
          CountUp(
            amount,
            style: ts(22, w: FontWeight.w800, c: C.royalPurple),
          ),
          const SizedBox(height: 2),
          Text(
            '$count active record${count == 1 ? '' : 's'}',
            style: ts(12, w: FontWeight.w500, c: C.mutedPurple),
          ),
        ],
      ),
    ),
  );

  Widget segmented() => Container(
    height: 44,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: C.segmentBg,
      borderRadius: BorderRadius.circular(30),
    ),
    child: LayoutBuilder(
      builder: (_, c) {
        final w = c.maxWidth / 3;
        return Stack(
          children: [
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
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                for (final x in _F.values)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => f = x),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: ts(
                            14,
                            w: f == x ? FontWeight.w600 : FontWeight.w500,
                            c: f == x ? Colors.white : C.bodyText,
                          ),
                          child: Text(labels[x]!),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );

  Widget card(BuildContext context, UtangRecord u) {
    final vs = visualStatusOf(u);
    final st = UtangStyle.of(vs);
    final balancePesos = u.outstandingBalanceCentavos / 100.0;
    final originalPesos = u.totalAmountCentavos / 100.0;
    final paidPesos = u.paidAmountCentavos / 100.0;
    final note = (u.description == null || u.description!.isEmpty)
        ? (u.isLent ? 'Pina-utang' : 'Inutang')
        : u.description!;

    String dueText;
    if (u.isSettled) {
      final settledDate = u.updatedAt ?? u.dueDate ?? u.createdAt;
      dueText = 'Settled ${_fmtFull(settledDate)}';
    } else if (u.dueDate != null) {
      dueText = 'Due ${_fmtFull(u.dueDate!)}';
    } else {
      dueText = 'No due date';
    }

    return Pressable(
      scale: .98,
      onTap: () => showUtangDetails(context, u, service: _utangService),
      child: Box(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Initials(initialsOf(u.personName)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    u.personName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(16, w: FontWeight.w600),
                  ),
                ),
                Text(
                  _peso(balancePesos),
                  style: ts(17, w: FontWeight.w700, c: C.royalPurple),
                ),
                const Icon(Icons.chevron_right, size: 18, color: C.mutedPurple),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Tag(
                  u.isLent ? 'Lent' : 'Borrowed',
                  bg: C.chipBg,
                  fg: C.chipText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(12, c: C.mutedPurple),
                  ),
                ),
              ],
            ),
            if (u.paidAmountCentavos > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Original: ${_peso(originalPesos)} • Paid: ${_peso(paidPesos)}',
                style: ts(12, c: C.mutedPurple),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: C.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: C.lightLavender),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(st.icon, size: 16, color: UtangStyle.dueColor(vs)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            dueText,
                            overflow: TextOverflow.ellipsis,
                            style: ts(
                              12,
                              w: FontWeight.w600,
                              c: UtangStyle.dueColor(vs),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tag(st.label, bg: st.bg, fg: st.text),
                ],
              ),
            ),
            if (!u.isSettled) ...[
              const SizedBox(height: 12),
              PButton(
                'Record Payment',
                Icons.payments,
                () => showPaymentDialog(context, u),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UtangRecord>>(
      stream: _utangService.watchUtangRecords(),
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
                      'Could not load utang records',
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

        final all = snapshot.data ?? <UtangRecord>[];
        final active = all.where((u) => !u.isSettled).toList(growable: false);
        final borrowedActive = active
            .where((u) => u.isBorrowed)
            .toList(growable: false);
        final lentActive = active
            .where((u) => u.isLent)
            .toList(growable: false);

        final toPayPesos =
            borrowedActive.fold<int>(
              0,
              (int sum, UtangRecord u) => sum + u.outstandingBalanceCentavos,
            ) /
            100.0;
        final toCollectPesos =
            lentActive.fold<int>(
              0,
              (int sum, UtangRecord u) => sum + u.outstandingBalanceCentavos,
            ) /
            100.0;

        final list =
            all.where((u) => f == _F.all || (f == _F.lent) == u.isLent).toList()
              ..sort((a, b) {
                if (a.isSettled != b.isSettled) {
                  return a.isSettled ? 1 : -1;
                }
                final aDue = a.dueDate;
                final bDue = b.dueDate;
                if (aDue != null && bDue != null) {
                  return aDue.compareTo(bDue);
                }
                if (aDue != null) return -1;
                if (bDue != null) return 1;
                return b.createdAt.compareTo(a.createdAt);
              });

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FadeSlide(
              child: Row(
                children: [
                  summary('Borrowed', toPayPesos, borrowedActive.length),
                  const SizedBox(width: 12),
                  summary('Lent', toCollectPesos, lentActive.length),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FadeSlide(delayMs: 80, child: segmented()),
            const SizedBox(height: 16),
            if (snapshot.connectionState == ConnectionState.waiting &&
                all.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: list.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Column(
                          children: [
                            const Dot(
                              Icons.handshake,
                              size: 64,
                              bg: C.lightLavender,
                              fg: C.royalPurple,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No utang records yet',
                              style: ts(15, w: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Keep track of money borrowed or lent with ease.',
                              textAlign: TextAlign.center,
                              style: ts(12, c: C.mutedPurple),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          for (int i = 0; i < list.length; i++)
                            FadeSlide(
                              key: ValueKey(list[i].id),
                              delayMs: 120 + i * 60,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: card(context, list[i]),
                              ),
                            ),
                        ],
                      ),
              ),
            const SizedBox(height: 4),
            PButton('Add Utang', Icons.add, () => showUtangDialog(context)),
          ],
        );
      },
    );
  }
}

/// Bottom sheet with the full breakdown of one utang record.
void showUtangDetails(
  BuildContext context,
  UtangRecord u, {
  UtangService? service,
}) {
  final utangService = service ?? UtangService();
  final originalPesos = u.totalAmountCentavos / 100.0;
  final paidPesos = u.paidAmountCentavos / 100.0;
  final balancePesos = u.outstandingBalanceCentavos / 100.0;
  final note = (u.description == null || u.description!.isEmpty)
      ? (u.isLent ? 'Pina-utang' : 'Inutang')
      : u.description!;

  Widget row(String l, String v, {Color? c, bool bold = false}) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(l, style: ts(13, c: C.bodyText)),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          v,
          textAlign: TextAlign.right,
          style: ts(
            13,
            w: bold ? FontWeight.w700 : FontWeight.w600,
            c: c ?? C.midnightPurple,
          ),
        ),
      ),
    ],
  );

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: C.midnightPurple.withValues(alpha: .6),
    builder: (sheet) => Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 6,
              decoration: BoxDecoration(
                color: C.lightLavender,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'UTANG DETAILS',
                        style: ts(11, w: FontWeight.w700, c: C.royalPurple),
                      ),
                      Text(
                        u.personName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ts(19, w: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: C.deepPurple),
                  onPressed: () => Navigator.pop(sheet),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: C.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: C.lightLavender),
              ),
              child: Column(
                children: [
                  row(
                    'Type',
                    u.isLent
                        ? 'Pina-utang (You Lent)'
                        : 'Inutang (You Borrowed)',
                  ),
                  const SizedBox(height: 10),
                  row('Purpose / Note', note),
                  const SizedBox(height: 10),
                  row('Original Amount', _peso(originalPesos), bold: true),
                  const SizedBox(height: 10),
                  row(
                    'Amount Paid',
                    _peso(paidPesos),
                    bold: true,
                    c: C.paidIcon,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(height: 1, color: C.lightLavender),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Remaining Balance',
                        style: ts(13, w: FontWeight.w600, c: C.bodyText),
                      ),
                      Text(
                        _peso(balancePesos),
                        style: ts(16, w: FontWeight.w800, c: C.royalPurple),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  row(
                    u.isSettled ? 'Settled On' : 'Due Date',
                    u.isSettled
                        ? _fmtFull(u.updatedAt ?? u.dueDate ?? u.createdAt)
                        : (u.dueDate != null ? _fmtFull(u.dueDate!) : 'None'),
                  ),
                  StreamBuilder<List<UtangPayment>>(
                    stream: utangService.watchPayments(u.id),
                    builder: (context, paySnap) {
                      final payments = paySnap.data ?? const <UtangPayment>[];
                      if (payments.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Divider(height: 1, color: C.lightLavender),
                          ),
                          Text(
                            'PAYMENT HISTORY',
                            style: ts(11, w: FontWeight.w700, c: C.bodyText),
                          ),
                          const SizedBox(height: 8),
                          for (final p in payments)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: row(
                                _fmtFull(p.paidAt),
                                _peso(p.amountCentavos / 100.0),
                                c: C.paidIcon,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (!u.isSettled)
              PButton('Record Payment', Icons.payments, () {
                Navigator.pop(sheet);
                showPaymentDialog(context, u);
              }),
            TextButton(
              onPressed: () async {
                try {
                  await utangService.deleteUtang(u.id);
                  if (sheet.mounted) Navigator.pop(sheet);
                  if (context.mounted) {
                    snack(context, 'Deleted record for ${u.personName}');
                  }
                } on UtangServiceException catch (e) {
                  if (context.mounted) snack(context, e.message);
                } on StateError {
                  if (context.mounted) {
                    snack(context, 'Please sign in first to delete a record.');
                  }
                }
              },
              child: Text(
                'Delete Record',
                style: ts(13, w: FontWeight.w600, c: C.error),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
