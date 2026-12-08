/// The reorder rule: days of cover per item, and how much to buy on the next
/// beat so the shelf lasts until the beat after that.
///
/// Deliberately not a forecast. The daily rate is the plain average of the
/// last few weeks' logged sales, and the order is that rate times the days
/// the stock has to last, less what is already on the shelf, rounded up to
/// the distributor's pack. A shopkeeper can check every number on the list
/// with a pencil.
///
/// All quantity arithmetic is exact integer arithmetic. The one fraction —
/// days of cover — is computed as a `double` only for display; every
/// decision compares integers.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'days.dart';
import 'quantity.dart';
import 'shop.dart';

/// The first beat on or after [today]. If today is a beat day, it is today.
Day nextBeat(Day today, BeatSettings s) {
  final diff = today - s.beatAnchor;
  if (diff <= 0) return s.beatAnchor;
  return s.beatAnchor + ceilDiv(diff, s.beatEveryDays) * s.beatEveryDays;
}

/// Stock on the shelf at the close of [today], worked out from the log.
class StockPosition {
  const StockPosition({
    required this.onHand,
    required this.lastCount,
    required this.short,
  });

  /// Never negative.
  final int onHand;

  /// The day of the count the figure starts from, or null if the item has
  /// never been counted and the figure is receipts less sales from zero.
  final Day? lastCount;

  /// True when the log sold more than it says the shop had. [onHand] is then
  /// 0, and the honest fix is a fresh shelf count.
  final bool short;
}

/// Walks one item's log up to and including [today]: start from the latest
/// count (or from zero), add receipts and take away sales logged after it.
/// Lines dated after [today] are ignored.
StockPosition stockOnHand(List<LogEntry> itemLog, Day today) {
  Day? countDay;
  var start = 0;
  for (final e in itemLog) {
    if (e.kind != LogKind.counted || e.day > today) continue;
    // `>=`: of two counts on one day, the one written later wins.
    if (countDay == null || e.day >= countDay) {
      countDay = e.day;
      start = e.qty;
    }
  }
  var stock = start;
  var short = false;
  // Same-day lines are already inside a closing count, so only later days
  // move the figure. Sales and receipts are summed per item, not walked day
  // by day, so a receipt logged after a sale on the same day still counts.
  for (final e in itemLog) {
    if (e.day > today) continue;
    if (countDay != null && e.day <= countDay) continue;
    if (e.kind == LogKind.sold) stock -= e.qty;
    if (e.kind == LogKind.received) stock += e.qty;
  }
  if (stock < 0) {
    short = true;
    stock = 0;
  }
  return StockPosition(onHand: stock, lastCount: countDay, short: short);
}

/// Units sold in the rate window and the number of days that window spans.
class SalesRate {
  const SalesRate(this.sold, this.days);

  /// Units sold in the window.
  final int sold;

  /// Days in the window: the configured window, or fewer for an item whose
  /// log is younger than that. 0 for an item with no log at all.
  final int days;

  bool get hasSales => sold > 0 && days > 0;

  /// Average units a day, for display only.
  double get perDay => days == 0 ? 0 : sold / days;

  /// Units this rate sells over [n] days, rounded up — a part-packet is
  /// still a packet the shop must have.
  int unitsOver(int n) => hasSales && n > 0 ? ceilDiv(sold * n, days) : 0;
}

/// Sales in the [windowDays] days ending with [today]. A new item is averaged
/// over the days since its first log line, so one week of history gives a
/// weekly average rather than a quarter of one.
SalesRate salesRate(List<LogEntry> itemLog, Day today, int windowDays) {
  Day? first;
  for (final e in itemLog) {
    if (e.day > today) continue;
    if (first == null || e.day < first) first = e.day;
  }
  if (first == null) return const SalesRate(0, 0);
  final span = today - first + 1;
  final days = span < windowDays ? span : windowDays;
  final from = today - days + 1;
  var sold = 0;
  for (final e in itemLog) {
    if (e.kind == LogKind.sold && e.day >= from && e.day <= today) {
      sold += e.qty;
    }
  }
  return SalesRate(sold, days);
}

/// What the buy list says about one item, most urgent first.
enum Verdict {
  /// Stock will run out before the order placed on the next beat arrives.
  /// Order on the beat and, if it matters, top up before then.
  runsOut('Runs out before the order arrives'),

  /// Order this on the next beat.
  buy('Buy on the next beat'),

  /// Enough on the shelf to last until the beat after next.
  enough('Enough stock'),

  /// More than the configured number of beats' worth on the shelf.
  overstock('Overstocked — skip'),

  /// Nothing sold in the window, so there is no rate to plan from.
  noSales('No recent sales');

  const Verdict(this.label);
  final String label;
}

/// One row of the plan.
class ItemPlan {
  const ItemPlan({
    required this.sku,
    required this.stock,
    required this.rate,
    required this.needUnits,
    required this.orderUnits,
    required this.verdict,
  });

  final Sku sku;
  final StockPosition stock;
  final SalesRate rate;

  /// Units the shelf must hold to last until the following delivery plus the
  /// safety days.
  final int needUnits;

  /// Units to order on the beat: need less stock, rounded up to whole packs.
  final int orderUnits;
  final Verdict verdict;

  int get orderPacks => orderUnits ~/ sku.packSize;

  /// Cost of the order in minor units, or null if the item has no cost price.
  int? get orderValueMinor =>
      sku.costMinor == 0 ? null : sku.costMinor * orderUnits;

  /// Days the current stock lasts at the current rate; null with no sales.
  double? get coverDays =>
      rate.hasSales ? stock.onHand * rate.days / rate.sold : null;

  /// The last day the stock lasts through, at the current rate.
  Day? runsOutOn(Day today) =>
      rate.hasSales ? today + (stock.onHand * rate.days) ~/ rate.sold : null;
}

/// The whole buy list for one day.
class ReorderPlan {
  const ReorderPlan({
    required this.today,
    required this.beat,
    required this.arrives,
    required this.lastsUntil,
    required this.items,
  });

  final Day today;

  /// The day the order is placed.
  final Day beat;

  /// The day that order reaches the shelf.
  final Day arrives;

  /// The day the order after this one reaches the shelf, plus safety days:
  /// the stock bought now has to last until here.
  final Day lastsUntil;

  /// Every item, most urgent first.
  final List<ItemPlan> items;

  /// Items to order: those that run out first, then the rest to buy.
  List<ItemPlan> get toBuy => items
      .where((p) => p.verdict == Verdict.runsOut || p.verdict == Verdict.buy)
      .toList();

  List<ItemPlan> withVerdict(Verdict v) =>
      items.where((p) => p.verdict == v).toList();

  /// Sum of the costed orders, in minor units.
  int get toBuyValueMinor =>
      toBuy.fold(0, (sum, p) => sum + (p.orderValueMinor ?? 0));

  /// Items on the list with no cost price, left out of [toBuyValueMinor].
  int get uncostedCount =>
      toBuy.where((p) => p.orderUnits > 0 && p.sku.costMinor == 0).length;
}

/// Plans one item.
ItemPlan planItem(Sku sku, List<LogEntry> itemLog, Day today, BeatSettings s) {
  final stock = stockOnHand(itemLog, today);
  final rate = salesRate(itemLog, today, s.windowDays);
  final beat = nextBeat(today, s);
  final untilArrival = beat + s.leadTimeDays - today;
  final horizon = untilArrival + s.beatEveryDays + s.safetyDays;

  if (!rate.hasSales) {
    return ItemPlan(
      sku: sku,
      stock: stock,
      rate: rate,
      needUnits: 0,
      orderUnits: 0,
      verdict: Verdict.noSales,
    );
  }

  final need = rate.unitsOver(horizon);
  final shortfall = need - stock.onHand;
  final order = shortfall <= 0
      ? 0
      : ceilDiv(shortfall, sku.packSize) * sku.packSize;

  // Cross-multiplied so the comparisons stay in integers:
  //   onHand / (sold / days) < untilArrival
  final lastsDays = stock.onHand * rate.days;
  final Verdict verdict;
  if (lastsDays < rate.sold * untilArrival) {
    verdict = Verdict.runsOut;
  } else if (order > 0) {
    verdict = Verdict.buy;
  } else if (lastsDays > rate.sold * s.overstockBeats * s.beatEveryDays) {
    verdict = Verdict.overstock;
  } else {
    verdict = Verdict.enough;
  }
  return ItemPlan(
    sku: sku,
    stock: stock,
    rate: rate,
    needUnits: need,
    orderUnits: order,
    verdict: verdict,
  );
}

/// Plans every item in [shop] as of [today].
ReorderPlan planShop(Shop shop, Day today) {
  final s = shop.settings;
  final beat = nextBeat(today, s);
  final byItem = <String, List<LogEntry>>{};
  for (final e in shop.entries) {
    (byItem[e.skuId] ??= []).add(e);
  }
  final items = [
    for (final sku in shop.skus)
      planItem(sku, byItem[sku.id] ?? const [], today, s),
  ];
  items.sort((a, b) {
    final v = a.verdict.index.compareTo(b.verdict.index);
    if (v != 0) return v;
    // Fewest days of cover first; compare onHandA/rateA with onHandB/rateB
    // by cross-multiplying, so the order never depends on rounding.
    if (a.rate.hasSales && b.rate.hasSales) {
      final c = (a.stock.onHand * a.rate.days * b.rate.sold).compareTo(
        b.stock.onHand * b.rate.days * a.rate.sold,
      );
      if (c != 0) return c;
    }
    return a.sku.name.toLowerCase().compareTo(b.sku.name.toLowerCase());
  });
  return ReorderPlan(
    today: today,
    beat: beat,
    arrives: beat + s.leadTimeDays,
    lastsUntil: beat + s.leadTimeDays + s.beatEveryDays + s.safetyDays,
    items: items,
  );
}
