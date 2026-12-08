import 'package:flutter_test/flutter_test.dart';
import 'package:khatam/domain/days.dart';
import 'package:khatam/domain/reorder.dart';
import 'package:khatam/domain/shop.dart';

final Day today = parseIsoDay('2026-12-08')!; // a Tuesday

var _n = 0;
LogEntry e(String sku, int dayOffset, LogKind kind, int qty) => LogEntry(
  id: 'e${_n++}',
  skuId: sku,
  day: today + dayOffset,
  kind: kind,
  qty: qty,
);

/// A count the day before a 28-day window, then [perDay] sold every day of
/// it, leaving [left] on the shelf tonight.
List<LogEntry> steady(String sku, int perDay, int left) => [
  e(sku, -28, LogKind.counted, left + perDay * 28),
  for (var d = -27; d <= 0; d++) e(sku, d, LogKind.sold, perDay),
];

void main() {
  group('nextBeat', () {
    test('an anchor in the future is the next beat', () {
      final s = BeatSettings(beatAnchor: today + 3);
      expect(nextBeat(today, s), today + 3);
    });
    test('today is a beat day when it lands on the cycle', () {
      final s = BeatSettings(beatAnchor: today - 14);
      expect(nextBeat(today, s), today);
    });
    test('steps forward whole cycles from a past anchor', () {
      expect(nextBeat(today, BeatSettings(beatAnchor: today - 10)), today + 4);
      expect(
        nextBeat(today, BeatSettings(beatAnchor: today - 1, beatEveryDays: 14)),
        today + 13,
      );
    });
  });

  group('stockOnHand', () {
    test('without a count: receipts less sales from zero', () {
      final p = stockOnHand([
        e('a', -3, LogKind.received, 50),
        e('a', -2, LogKind.sold, 12),
        e('a', 0, LogKind.sold, 8),
      ], today);
      expect(p.onHand, 30);
      expect(p.lastCount, isNull);
      expect(p.short, isFalse);
    });

    test('a count is closing stock: same-day lines are inside it', () {
      final p = stockOnHand([
        e('a', -5, LogKind.received, 100),
        e('a', -2, LogKind.sold, 7),
        e('a', -2, LogKind.counted, 40),
        e('a', -1, LogKind.sold, 5),
        e('a', 0, LogKind.received, 24),
      ], today);
      expect(p.onHand, 40 - 5 + 24);
      expect(p.lastCount, today - 2);
    });

    test('the latest count wins, and of two on one day the later line', () {
      final p = stockOnHand([
        e('a', -1, LogKind.counted, 10),
        e('a', -4, LogKind.counted, 99),
        e('a', -1, LogKind.counted, 12),
      ], today);
      expect(p.onHand, 12);
    });

    test('lines after today are ignored', () {
      final p = stockOnHand([
        e('a', 0, LogKind.counted, 10),
        e('a', 1, LogKind.sold, 10),
        e('a', 2, LogKind.counted, 999),
      ], today);
      expect(p.onHand, 10);
    });

    test('selling more than the log had is flagged, not shown negative', () {
      final p = stockOnHand([
        e('a', -2, LogKind.counted, 5),
        e('a', 0, LogKind.sold, 9),
      ], today);
      expect(p.onHand, 0);
      expect(p.short, isTrue);
    });
  });

  group('salesRate', () {
    test('averages over the window, ignoring sales before it', () {
      final log = [e('a', -40, LogKind.sold, 1000), ...steady('a', 10, 20)];
      final r = salesRate(log, today, 28);
      expect(r.sold, 280);
      expect(r.days, 28);
      expect(r.perDay, 10);
    });

    test('a young item is averaged over its own days, not the window', () {
      final r = salesRate(
        [
          e('a', -6, LogKind.received, 50),
          e('a', -3, LogKind.sold, 7),
          e('a', 0, LogKind.sold, 7),
        ],
        today,
        28,
      );
      expect(r.days, 7);
      expect(r.sold, 14);
    });

    test('an item with no log has no rate', () {
      final r = salesRate(const [], today, 28);
      expect(r.days, 0);
      expect(r.hasSales, isFalse);
      expect(r.unitsOver(10), 0);
    });

    test('units over a span round up, never down', () {
      expect(const SalesRate(10, 3).unitsOver(1), 4); // 3.33 → 4
      expect(const SalesRate(10, 5).unitsOver(1), 2); // exact
    });
  });

  group('planItem — the worked example', () {
    // Beat in 2 days, goods the day after, weekly, 2 safety days:
    // the stock bought must last 2 + 1 + 7 + 2 = 12 days from tonight.
    final s = BeatSettings(beatAnchor: today + 2);
    Sku sku(String id, {int pack = 1, int cost = 0}) =>
        Sku(id: id, name: id, packSize: pack, costMinor: cost);

    test('runs out before the order arrives', () {
      final p = planItem(sku('a', pack: 24), steady('a', 10, 20), today, s);
      expect(p.stock.onHand, 20);
      expect(p.coverDays, 2.0);
      expect(p.needUnits, 120); // 10/day × 12 days
      expect(p.orderUnits, 120); // 100 short → 5 packs of 24 = 120
      expect(p.orderPacks, 5);
      expect(p.verdict, Verdict.runsOut);
      expect(p.runsOutOn(today), today + 2);
    });

    test('lasts to the delivery but not beyond: buy, rounded to the pack', () {
      final p = planItem(sku('b', pack: 12), steady('b', 10, 100), today, s);
      expect(p.orderUnits, 24); // 20 short → 2 packs of 12
      expect(p.verdict, Verdict.buy);
    });

    test('covers until the following delivery: nothing to buy', () {
      final p = planItem(sku('c'), steady('c', 10, 130), today, s);
      expect(p.orderUnits, 0);
      expect(p.verdict, Verdict.enough);
    });

    test('more than four beats of stock is overstocked', () {
      final p = planItem(sku('d'), steady('d', 10, 300), today, s);
      expect(p.coverDays, 30.0);
      expect(p.verdict, Verdict.overstock);
      // Exactly four beats (28 days) is not over.
      expect(
        planItem(sku('d'), steady('d', 10, 280), today, s).verdict,
        Verdict.enough,
      );
    });

    test('no sales in the window: no rate, nothing ordered', () {
      final p = planItem(
        sku('e'),
        [e('e', -60, LogKind.sold, 5), e('e', -50, LogKind.counted, 40)],
        today,
        s,
      );
      expect(p.verdict, Verdict.noSales);
      expect(p.orderUnits, 0);
      expect(p.coverDays, isNull);
      expect(p.stock.onHand, 40);
    });

    test('order value is cost × units, and unpriced items have none', () {
      final priced = planItem(
        sku('a', pack: 24, cost: 900),
        steady('a', 10, 20),
        today,
        s,
      );
      expect(priced.orderValueMinor, 120 * 900);
      final unpriced = planItem(sku('a'), steady('a', 10, 20), today, s);
      expect(unpriced.orderValueMinor, isNull);
    });

    test('on a beat day with on-the-spot delivery the horizon is one beat '
        'plus safety', () {
      final spot = BeatSettings(beatAnchor: today, leadTimeDays: 0);
      final p = planItem(sku('f'), steady('f', 10, 0), today, spot);
      expect(p.needUnits, 90); // 0 + 0 + 7 + 2 days
      expect(p.orderUnits, 90);
      // Arrival is today, so nothing "runs out before it arrives".
      expect(p.verdict, Verdict.buy);
    });

    test('a longer lead time pushes an item into runs-out', () {
      final slow = BeatSettings(beatAnchor: today + 2, leadTimeDays: 5);
      final p = planItem(sku('g'), steady('g', 10, 60), today, slow);
      expect(p.verdict, Verdict.runsOut); // 6 days of cover < 7 to arrival
      expect(p.needUnits, 10 * (7 + 7 + 2));
      expect(p.orderUnits, 160 - 60);
    });
  });

  group('planShop', () {
    test('sorts by urgency, then by fewest days of cover', () {
      final shop = Shop(
        settings: BeatSettings(beatAnchor: today + 2),
        skus: const [
          Sku(id: 'enough', name: 'Enough'),
          Sku(id: 'buy', name: 'Buy'),
          Sku(id: 'out2', name: 'Out two days'),
          Sku(id: 'none', name: 'Nothing sold'),
          Sku(id: 'out1', name: 'Out one day', costMinor: 250),
        ],
        entries: [
          ...steady('enough', 10, 130),
          ...steady('buy', 10, 100),
          ...steady('out2', 10, 20),
          ...steady('out1', 10, 10),
        ],
      );
      final plan = planShop(shop, today);
      expect(plan.items.map((p) => p.sku.id), [
        'out1',
        'out2',
        'buy',
        'enough',
        'none',
      ]);
      expect(plan.beat, today + 2);
      expect(plan.arrives, today + 3);
      expect(plan.lastsUntil, today + 12);
      expect(plan.toBuy.map((p) => p.sku.id), ['out1', 'out2', 'buy']);
      expect(plan.toBuyValueMinor, 110 * 250);
      expect(plan.uncostedCount, 2);
    });
  });
}
