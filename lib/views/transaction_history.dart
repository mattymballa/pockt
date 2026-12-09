// 10 - Transaction History (opened from Home → "View All Transactions")
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'widgets.dart';

class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({super.key});
  @override
  State<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  int filter = 0;
  static const labels = [
    'All',
    'Expenses',
    'Savings',
    'Utang',
    'Bills',
    'Money In',
  ];
  static const icons = [
    Icons.apps,
    Icons.shopping_bag,
    Icons.savings,
    Icons.handshake,
    Icons.credit_card,
    Icons.south_west,
  ];

  bool matches(Txn t) {
    switch (filter) {
      case 1:
        return t.kind == TxKind.expense;
      case 2:
        return t.kind == TxKind.savings;
      case 3:
        return t.kind == TxKind.utang;
      case 4:
        return t.kind == TxKind.subscription;
      case 5:
        return t.amount > 0;
      default:
        return true;
    }
  }

  Widget chip(int i) {
    final sel = filter == i;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Pressable(
        onTap: () => setState(() => filter = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: sel ? C.royalPurple : C.lightLavender,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icons[i],
                size: 16,
                color: sel ? Colors.white : C.deepPurple,
              ),
              const SizedBox(width: 6),
              Text(
                labels[i],
                style: ts(
                  12,
                  w: FontWeight.w600,
                  c: sel ? Colors.white : C.deepPurple,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget row(Txn t) {
    final inn = t.amount > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Dot(
            t.icon,
            bg: inn ? C.lightLavender : C.surfaceLow,
            fg: inn ? C.royalPurple : C.deepPurple,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(15, w: FontWeight.w600),
                ),
                Text(
                  '${t.sub} • ${fmtTime(t.at)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(12, c: inn ? C.royalPurple : C.bodyText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${inn ? '+' : '-'}${peso(t.amount.abs())}',
            style: ts(
              14,
              w: FontWeight.w700,
              c: inn ? C.royalPurple : C.midnightPurple,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leadingWidth: 56,
      leading: const Center(child: RoundBack()),
      title: Text(
        'Transaction History',
        style: ts(18, w: FontWeight.w700, c: C.deepPurple),
      ),
    ),
    body: ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        // TODO(BACKEND): page / filter this on the server once there are many transactions.
        final list = data.transactions.where(matches).toList();
        final out = list
            .where((t) => t.amount < 0)
            .fold(0.0, (s, t) => s + -t.amount);
        final inn = list
            .where((t) => t.amount > 0)
            .fold(0.0, (s, t) => s + t.amount);

        final groups = <DateTime, List<Txn>>{};
        for (final t in list) {
          groups.putIfAbsent(dayOnly(t.at), () => []).add(t);
        }
        final days = groups.keys.toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FadeSlide(
              child: deepCard(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MONEY OUT',
                                style: ts(
                                  11,
                                  w: FontWeight.w700,
                                  c: C.lightLavender,
                                ),
                              ),
                              const SizedBox(height: 4),
                              CountUp(
                                out,
                                style: ts(
                                  22,
                                  w: FontWeight.w800,
                                  c: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MONEY IN',
                                style: ts(
                                  11,
                                  w: FontWeight.w700,
                                  c: C.lightLavender,
                                ),
                              ),
                              const SizedBox(height: 4),
                              CountUp(
                                inn,
                                style: ts(
                                  22,
                                  w: FontWeight.w800,
                                  c: C.brightLavender,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${list.length} transaction${list.length == 1 ? '' : 's'} • ${labels[filter]}',
                      style: ts(11, w: FontWeight.w600, c: C.lightLavender),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FadeSlide(
              delayMs: 80,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [for (int i = 0; i < labels.length; i++) chip(i)],
                ),
              ),
            ),
            if (list.isEmpty)
              FadeSlide(
                delayMs: 140,
                child: Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: Column(
                    children: [
                      const Dot(
                        Icons.receipt_long,
                        size: 64,
                        bg: C.lightLavender,
                        fg: C.royalPurple,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No transactions found',
                        style: ts(16, w: FontWeight.w700),
                      ),
                      Text(
                        'Try a different filter.',
                        style: ts(12, c: C.bodyText),
                      ),
                    ],
                  ),
                ),
              ),
            for (int i = 0; i < days.length; i++)
              FadeSlide(
                key: ValueKey('${days[i]}-$filter'),
                delayMs: 120 + i * 60,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 18, bottom: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            dayLabel(days[i]).toUpperCase(),
                            style: ts(12, w: FontWeight.w700, c: C.bodyText),
                          ),
                          Builder(
                            builder: (_) {
                              final net = groups[days[i]]!.fold(
                                0.0,
                                (s, t) => s + t.amount,
                              );
                              return Text(
                                '${net >= 0 ? '+' : '-'}${peso(net.abs())}',
                                style: ts(
                                  12,
                                  w: FontWeight.w600,
                                  c: C.bodyText,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Box(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          for (int n = 0; n < groups[days[i]]!.length; n++) ...[
                            row(groups[days[i]]![n]),
                            if (n < groups[days[i]]!.length - 1)
                              const Divider(height: 1, color: C.lightLavender),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
        );
      },
    ),
  );
}
