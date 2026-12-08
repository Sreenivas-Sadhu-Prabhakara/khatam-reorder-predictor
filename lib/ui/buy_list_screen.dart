import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/buy_list.dart';
import '../domain/days.dart';
import '../domain/money.dart';
import '../domain/reorder.dart';
import 'app_scope.dart';
import 'home_shell.dart';
import 'theme.dart';

/// The point of the app: what to buy on the next beat, most urgent first.
class BuyListScreen extends StatelessWidget {
  const BuyListScreen({super.key});

  Future<void> _copy(BuildContext context, String text, String what) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } on Exception {
      // Some browsers and locked-down phones refuse the clipboard. Show the
      // text instead, so the list is never out of reach.
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('$what — select and copy'),
          content: SingleChildScrollView(child: SelectableText(text)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$what copied — paste it anywhere.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ShopScope.of(context);
    final shop = store.shop;
    final plan = store.plan;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Khatam'),
        actions: [
          if (plan.items.isNotEmpty)
            IconButton(
              tooltip: 'Copy all items as CSV',
              icon: const Icon(Icons.table_view_outlined),
              onPressed: () =>
                  _copy(context, planCsv(shop, plan), 'CSV of every item'),
            ),
        ],
      ),
      body: SafeArea(
        child: shop.skus.isEmpty
            ? const _EmptyShop()
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  if (store.saveError != null)
                    _Banner(text: store.saveError!, error: true),
                  if (!store.isPersistent)
                    const _Banner(
                      text:
                          'This device gave the app no storage. The list '
                          'works, but nothing will be kept after closing.',
                      error: true,
                    ),
                  _BeatCard(plan: plan),
                  const SizedBox(height: 12),
                  _Summary(plan: plan, currency: shop.currency),
                  const SizedBox(height: 12),
                  if (plan.toBuy.isNotEmpty)
                    FilledButton.icon(
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy the buy list'),
                      onPressed: () =>
                          _copy(context, buyListText(shop, plan), 'Buy list'),
                    ),
                  for (final v in Verdict.values)
                    ..._section(context, plan, v, theme),
                ],
              ),
      ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    ReorderPlan plan,
    Verdict v,
    ThemeData theme,
  ) {
    final rows = plan.withVerdict(v);
    if (rows.isEmpty) return const [];
    final ink = AppTheme.verdictInk(v, theme.colorScheme);
    return [
      Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 4),
        child: Semantics(
          header: true,
          child: Text(
            '${v.label} (${rows.length})',
            style: theme.textTheme.titleMedium?.copyWith(color: ink),
          ),
        ),
      ),
      for (final p in rows) _ItemRow(plan: p, today: plan.today, ink: ink),
    ];
  }
}

class _BeatCard extends StatelessWidget {
  const _BeatCard({required this.plan});
  final ReorderPlan plan;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Next beat: ${shortDay(plan.beat)} '
              '(${relativeDay(plan.beat, plan.today)})',
              style: t.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Goods arrive ${shortDay(plan.arrives)}. What you buy must last '
              'until ${shortDay(plan.lastsUntil)}, when the order after that '
              'lands, plus safety days.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.plan, required this.currency});
  final ReorderPlan plan;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final buy = plan.toBuy.length;
    final runsOut = plan.withVerdict(Verdict.runsOut).length;
    final missing = plan.uncostedCount;
    final value = formatMoney(plan.toBuyValueMinor, currency);
    return Wrap(
      spacing: 24,
      runSpacing: 8,
      children: [
        _Stat(label: 'To buy', value: '$buy', style: t),
        _Stat(label: 'Run out first', value: '$runsOut', style: t),
        _Stat(
          label: missing == 0 ? 'Estimated cost' : 'Cost (+$missing unpriced)',
          value: value,
          style: t,
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.style});
  final String label;
  final String value;
  final TextTheme style;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: style.bodySmall),
      Text(value, style: style.headlineSmall),
    ],
  );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.plan, required this.today, required this.ink});
  final ItemPlan plan;
  final Day today;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final t = Theme.of(context).textTheme;
    final unit = p.sku.unit;
    final facts = <String>[
      'Have ${p.stock.onHand} $unit',
      if (p.rate.hasSales)
        'sells ${p.rate.perDay.toStringAsFixed(1)}/day '
            '(${p.rate.sold} in ${p.rate.days} days)',
      if (p.rate.hasSales)
        '${formatCover(p.coverDays)} days of cover — lasts to '
            '${shortDay(p.runsOutOn(today)!)}',
      if (!p.rate.hasSales && p.rate.days > 0)
        'nothing sold in ${p.rate.days} days',
      if (!p.rate.hasSales && p.rate.days == 0) 'no log yet',
      if (p.stock.short) 'log sold more than it had — count the shelf',
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(p.sku.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(facts.join(' · ')),
          if (p.orderUnits > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Order ${formatOrder(p)}',
                style: t.titleMedium?.copyWith(color: ink),
              ),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: error ? s.errorContainer : s.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: error ? s.onErrorContainer : s.onSecondaryContainer,
        ),
      ),
    );
  }
}

class _EmptyShop extends StatelessWidget {
  const _EmptyShop();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('No items yet', style: t.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'Add the items you restock on the beat, log what sells each day, '
          'and this screen lists what to buy before the distributor comes — '
          'sized to last until the delivery after next.',
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => HomeShell.goTo(context, HomeShell.itemsTab),
          child: const Text('Add your items'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => ShopScope.read(context).loadSample(),
          child: const Text('Try the example shop'),
        ),
      ],
    );
  }
}
