import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatam/data/sample_shop.dart';
import 'package:khatam/domain/days.dart';
import 'package:khatam/domain/money.dart';
import 'package:khatam/domain/reorder.dart';
import 'package:khatam/domain/shop.dart';

final Day today = parseIsoDay('2026-12-08')!;

void main() {
  test('a shop survives the storage format unchanged', () {
    final shop = Shop(
      name: 'Lakshmi Stores',
      currency: Currency.php,
      settings: BeatSettings(
        beatAnchor: today + 3,
        beatEveryDays: 14,
        leadTimeDays: 2,
        safetyDays: 3,
        windowDays: 21,
        overstockBeats: 3,
      ),
      skus: const [
        Sku(id: 's1', name: 'Coffee 3-in-1', unit: 'sachet', packSize: 30),
        Sku(id: 's2', name: 'Sardines', costMinor: 2350),
      ],
      entries: [
        LogEntry(
          id: 'e1',
          skuId: 's1',
          day: today,
          kind: LogKind.counted,
          qty: 0,
        ),
        LogEntry(
          id: 'e2',
          skuId: 's2',
          day: today - 1,
          kind: LogKind.sold,
          qty: 4,
        ),
      ],
    );
    final back = Shop.fromJson(jsonDecode(jsonEncode(shop.toJson())), today);
    expect(jsonEncode(back.toJson()), jsonEncode(shop.toJson()));
    expect(back.currency, Currency.php);
    expect(back.settings.beatEveryDays, 14);
    expect(back.skus[0].packSize, 30);
    expect(back.entries[0].kind, LogKind.counted);
  });

  test('bad lines are dropped, not trusted', () {
    final shop = Shop.fromJson({
      'skus': [
        {'id': 's1', 'name': 'Rice 5kg', 'pack': 0, 'cost': -5},
        {'id': 's1', 'name': 'Duplicate id'},
        {'id': 's2', 'name': '  '},
        'junk',
      ],
      'entries': [
        {
          'id': 'e1',
          'sku': 's1',
          'day': '2026-12-01',
          'kind': 'sold',
          'qty': 3,
        },
        {
          'id': 'e2',
          'sku': 'gone',
          'day': '2026-12-01',
          'kind': 'sold',
          'qty': 3,
        },
        {
          'id': 'e3',
          'sku': 's1',
          'day': '2026-13-01',
          'kind': 'sold',
          'qty': 3,
        },
        {
          'id': 'e4',
          'sku': 's1',
          'day': '2026-12-01',
          'kind': 'stolen',
          'qty': 3,
        },
        {
          'id': 'e5',
          'sku': 's1',
          'day': '2026-12-01',
          'kind': 'sold',
          'qty': -1,
        },
      ],
      'settings': {'every': 0},
    }, today);
    expect(shop.skus.map((s) => s.name), ['Rice 5kg']);
    expect(shop.skus.single.packSize, 1);
    expect(shop.skus.single.costMinor, 0);
    expect(shop.entries.map((e) => e.id), ['e1']);
    // Invalid settings fall back to defaults anchored on today.
    expect(shop.settings.beatEveryDays, 7);
    expect(shop.settings.beatAnchor, today);
  });

  test('a document that is not a shop is a format error', () {
    expect(() => Shop.fromJson([1, 2], today), throwsFormatException);
  });

  test('names match ignoring case and spacing', () {
    final shop = Shop(
      settings: BeatSettings(beatAnchor: today),
      skus: const [Sku(id: 's1', name: 'Parle G 70g')],
    );
    expect(shop.skuByName('  parle   g 70G ')?.id, 's1');
    expect(shop.skuByName('Parle'), isNull);
  });

  test('deleting an item deletes its log', () {
    final shop = Shop(
      settings: BeatSettings(beatAnchor: today),
      skus: const [
        Sku(id: 'a', name: 'A'),
        Sku(id: 'b', name: 'B'),
      ],
      entries: [
        LogEntry(id: '1', skuId: 'a', day: today, kind: LogKind.sold, qty: 1),
        LogEntry(id: '2', skuId: 'b', day: today, kind: LogKind.sold, qty: 1),
      ],
    ).withoutSku('a');
    expect(shop.skus.map((s) => s.id), ['b']);
    expect(shop.entries.map((e) => e.id), ['2']);
  });

  test('the example shop gives a list with something in every lane', () {
    final shop = sampleShop(today);
    final plan = planShop(shop, today);
    // Every closing count the example promises is what the log works out.
    expect(
      plan.items.firstWhere((p) => p.sku.name == 'Biscuits 70g').stock.onHand,
      30,
    );
    expect(plan.withVerdict(Verdict.runsOut), isNotEmpty);
    expect(plan.withVerdict(Verdict.buy), isNotEmpty);
    expect(plan.withVerdict(Verdict.overstock), isNotEmpty);
    expect(dateOf(plan.beat).weekday, DateTime.thursday);
  });
}
