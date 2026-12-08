import 'package:flutter_test/flutter_test.dart';
import 'package:khatam/domain/buy_list.dart';
import 'package:khatam/domain/days.dart';
import 'package:khatam/domain/reorder.dart';
import 'package:khatam/domain/shop.dart';

final Day today = parseIsoDay('2026-12-08')!;

var _n = 0;
List<LogEntry> steady(String sku, int perDay, int left) => [
  LogEntry(
    id: 'e${_n++}',
    skuId: sku,
    day: today - 28,
    kind: LogKind.counted,
    qty: left + perDay * 28,
  ),
  for (var d = -27; d <= 0; d++)
    LogEntry(
      id: 'e${_n++}',
      skuId: sku,
      day: today + d,
      kind: LogKind.sold,
      qty: perDay,
    ),
];

void main() {
  final shop = Shop(
    name: 'Sri Ganesh Kirana',
    settings: BeatSettings(beatAnchor: today + 2),
    skus: const [
      Sku(id: 'a', name: 'Biscuits 70g', packSize: 24, costMinor: 900),
      Sku(id: 'b', name: 'Matchbox', unit: 'box'),
      Sku(id: 'c', name: 'Shampoo sachet'),
      Sku(id: 'd', name: '=SUM(A1)'),
    ],
    entries: [
      ...steady('a', 10, 20),
      ...steady('b', 1, 2),
      ...steady('c', 2, 200),
    ],
  );
  final plan = planShop(shop, today);

  test('formatCover never rounds up into false comfort', () {
    expect(formatCover(null), '–');
    expect(formatCover(0), '0.0');
    expect(formatCover(0.96), '0.9');
    expect(formatCover(3.5), '3.5');
    expect(formatCover(12.4), '12');
    expect(formatCover(150), '99+');
  });

  test('the printed list', () {
    expect(buyListText(shop, plan), '''
BUY LIST — Sri Ganesh Kirana
Made Tue 8 Dec 2026
Order on Thu 10 Dec · arrives Fri 11 Dec · lasts until Sun 20 Dec

RUNS OUT BEFORE THE ORDER ARRIVES
[ ] Biscuits 70g — 5 packs of 24 = 120 pcs (have 20, 2.0 days)
[ ] Matchbox — 10 box (have 2, 2.0 days)

Estimated cost: ₹1,080 (+ 1 item with no cost price)

SKIP — OVERSTOCKED
    Shampoo sachet (have 200, 99+ days)''');
  });

  test('an empty list says so', () {
    final calm = Shop(
      settings: BeatSettings(beatAnchor: today + 2),
      skus: const [Sku(id: 'c', name: 'Shampoo sachet')],
      entries: steady('c', 2, 30),
    );
    final text = buyListText(calm, planShop(calm, today));
    expect(text, startsWith('BUY LIST\n'));
    expect(text, contains('Nothing to buy'));
  });

  test('the CSV has every item and guards against formulas', () {
    final csv = planCsv(shop, plan).trim().split('\n');
    expect(csv, hasLength(5));
    expect(
      csv[0],
      'item,unit,verdict,on_hand,sold_in_window,window_days,per_day,'
      'days_of_cover,need_until_2026-12-20,pack_size,order_units,unit_cost,'
      'order_value_INR',
    );
    expect(
      csv[1],
      'Biscuits 70g,pcs,runsOut,20,280,28,10.00,2.0,120,24,120,9.00,1080.00',
    );
    expect(csv.last, startsWith("'=SUM(A1),pcs,noSales,0,0,0,"));
  });
}
