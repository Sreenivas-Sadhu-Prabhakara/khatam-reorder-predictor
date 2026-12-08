import '../domain/days.dart';
import '../domain/money.dart';
import '../domain/shop.dart';

/// A made-up shop for trying the app: a handful of everyday items with four
/// weeks of sales, a beat every Thursday and next-day delivery.
///
/// Labelled as an example everywhere it appears. The sales are generated
/// from fixed weekly patterns — no randomness — so the same day always gives
/// the same buy list.
Shop sampleShop(Day today) {
  // (name, unit, pack, cost in paise, units sold Mon..Sun, closing count)
  const items = <(String, String, int, int, List<int>, int)>[
    ('Biscuits 70g', 'pcs', 24, 900, [10, 9, 11, 10, 12, 16, 18], 30),
    ('Toned milk 500ml', 'pouch', 12, 2700, [22, 20, 21, 22, 24, 28, 30], 40),
    ('Washing powder 1kg', 'pcs', 6, 9500, [1, 0, 1, 1, 0, 2, 2], 9),
    ('Shampoo sachet', 'sachet', 16, 100, [14, 12, 15, 13, 14, 20, 22], 160),
    ('Instant noodles', 'pcs', 12, 1300, [6, 5, 6, 7, 8, 9, 10], 20),
    ('Sunflower oil 1L', 'bottle', 10, 14500, [2, 2, 1, 2, 3, 3, 3], 5),
    ('Matchbox', 'pcs', 10, 100, [0, 1, 0, 0, 1, 0, 1], 60),
    ('Toothpaste 100g', 'pcs', 12, 5200, [1, 1, 2, 1, 1, 2, 2], 4),
  ];
  // Thursday on or before today, so the anchor sits in the past.
  final weekday = dateOf(today).weekday; // Mon = 1
  final thursday = today - ((weekday - DateTime.thursday) % 7);

  final skus = <Sku>[];
  final entries = <LogEntry>[];
  var n = 0;
  for (final (name, unit, pack, cost, week, closing) in items) {
    final sku = Sku(
      id: 'sample-${skus.length}',
      name: name,
      unit: unit,
      packSize: pack,
      costMinor: cost,
    );
    skus.add(sku);
    // A shelf count 29 days ago, then four weeks of sales.
    entries.add(
      LogEntry(
        id: 'sample-e${n++}',
        skuId: sku.id,
        day: today - 29,
        kind: LogKind.counted,
        qty: closing + week.fold(0, (a, b) => a + b) * 4,
      ),
    );
    for (var d = today - 27; d <= today; d++) {
      final sold = week[dateOf(d).weekday - 1];
      if (sold == 0) continue;
      entries.add(
        LogEntry(
          id: 'sample-e${n++}',
          skuId: sku.id,
          day: d,
          kind: LogKind.sold,
          qty: sold,
        ),
      );
    }
  }
  return Shop(
    name: 'Example shop',
    currency: Currency.inr,
    settings: BeatSettings(beatAnchor: thursday),
    skus: skus,
    entries: entries,
  );
}
