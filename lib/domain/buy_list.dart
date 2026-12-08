/// The printable "buy before next beat" list and the full CSV.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'days.dart';
import 'money.dart';
import 'reorder.dart';
import 'shop.dart';

/// `3.5`, `12`, `40+` — days of cover as a person would say it.
String formatCover(double? days) {
  if (days == null) return '–';
  if (days >= 99.5) return '99+';
  if (days >= 10) return days.round().toString();
  // One decimal from integer tenths, rounded down, so "0.96 days" is never
  // shown as a reassuring "1.0".
  final tenths = (days * 10).floor();
  return '${tenths ~/ 10}.${tenths % 10}';
}

/// `2 cases of 24 = 48 pcs` or `7 pcs`.
String formatOrder(ItemPlan p) {
  final unit = p.sku.unit;
  if (p.sku.packSize == 1) return '${p.orderUnits} $unit';
  final packs = p.orderPacks;
  return '$packs ${packs == 1 ? 'pack' : 'packs'} of ${p.sku.packSize} = '
      '${p.orderUnits} $unit';
}

/// The list to hand the salesman, or to tick off at the counter.
String buyListText(Shop shop, ReorderPlan plan) {
  final out = StringBuffer();
  final title = shop.name.trim().isEmpty
      ? 'BUY LIST'
      : 'BUY LIST — ${shop.name.trim()}';
  out.writeln(title);
  out.writeln('Made ${longDay(plan.today)}');
  out.writeln(
    'Order on ${shortDay(plan.beat)} · arrives ${shortDay(plan.arrives)} · '
    'lasts until ${shortDay(plan.lastsUntil)}',
  );

  void section(String heading, List<ItemPlan> rows) {
    if (rows.isEmpty) return;
    out.writeln();
    out.writeln(heading);
    for (final p in rows) {
      out.writeln(
        '[ ] ${p.sku.name} — ${formatOrder(p)} '
        '(have ${p.stock.onHand}, ${formatCover(p.coverDays)} days)',
      );
    }
  }

  section(
    'RUNS OUT BEFORE THE ORDER ARRIVES',
    plan.withVerdict(Verdict.runsOut),
  );
  section('BUY', plan.withVerdict(Verdict.buy));

  if (plan.toBuy.isEmpty) {
    out.writeln();
    out.writeln('Nothing to buy: every item lasts until the next delivery.');
  } else {
    out.writeln();
    final value = formatMoney(plan.toBuyValueMinor, shop.currency);
    final missing = plan.uncostedCount;
    out.writeln(
      'Estimated cost: $value'
      '${missing == 0 ? '' : ' (+ $missing ${missing == 1 ? 'item' : 'items'} with no cost price)'}',
    );
  }

  final over = plan.withVerdict(Verdict.overstock);
  if (over.isNotEmpty) {
    out.writeln();
    out.writeln('SKIP — OVERSTOCKED');
    for (final p in over) {
      out.writeln(
        '    ${p.sku.name} (have ${p.stock.onHand}, '
        '${formatCover(p.coverDays)} days)',
      );
    }
  }
  return out.toString().trimRight();
}

String _csvCell(String v) {
  // A leading = + - @ makes a spreadsheet run the cell as a formula.
  final safe = RegExp(r'^[=+\-@]').hasMatch(v) ? "'$v" : v;
  if (!RegExp(r'[",\r\n]').hasMatch(safe)) return safe;
  return '"${safe.replaceAll('"', '""')}"';
}

/// Every item, one row each, for a spreadsheet or the accountant.
String planCsv(Shop shop, ReorderPlan plan) {
  final rows = <List<String>>[
    [
      'item',
      'unit',
      'verdict',
      'on_hand',
      'sold_in_window',
      'window_days',
      'per_day',
      'days_of_cover',
      'need_until_${isoDay(plan.lastsUntil)}',
      'pack_size',
      'order_units',
      'unit_cost',
      'order_value_${shop.currency.code}',
    ],
    for (final p in plan.items)
      [
        p.sku.name,
        p.sku.unit,
        p.verdict.name,
        '${p.stock.onHand}',
        '${p.rate.sold}',
        '${p.rate.days}',
        p.rate.perDay.toStringAsFixed(2),
        p.coverDays == null ? '' : p.coverDays!.toStringAsFixed(1),
        '${p.needUnits}',
        '${p.sku.packSize}',
        '${p.orderUnits}',
        p.sku.costMinor == 0 ? '' : minorToDecimal(p.sku.costMinor),
        p.orderValueMinor == null ? '' : minorToDecimal(p.orderValueMinor!),
      ],
  ];
  return '${rows.map((r) => r.map(_csvCell).join(',')).join('\n')}\n';
}
