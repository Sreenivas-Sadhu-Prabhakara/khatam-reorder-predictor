/// The shop's item list, its daily stock log and its beat settings, and the
/// storage format for all three.
///
/// Immutable: every change returns a new [Shop], so the screen, the saved
/// copy and the buy list can never disagree about what the log says.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'days.dart';
import 'money.dart';
import 'quantity.dart';

/// One item the shop restocks: "Parle-G 70g", "Surf Excel 1kg".
class Sku {
  const Sku({
    required this.id,
    required this.name,
    this.unit = 'pcs',
    this.packSize = 1,
    this.costMinor = 0,
  });

  final String id;
  final String name;

  /// What one unit of stock is called on the shelf: pcs, packets, bottles.
  final String unit;

  /// How many units the distributor sells at a time (a case, an outer, a
  /// strip). The buy list rounds every order up to a whole number of these.
  final int packSize;

  /// Buying price of one unit, in paise or centavos. 0 means not entered,
  /// and the item is left out of the order-value estimate, not costed at 0.
  final int costMinor;

  Sku copyWith({String? name, String? unit, int? packSize, int? costMinor}) =>
      Sku(
        id: id,
        name: name ?? this.name,
        unit: unit ?? this.unit,
        packSize: packSize ?? this.packSize,
        costMinor: costMinor ?? this.costMinor,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'unit': unit,
    'pack': packSize,
    'cost': costMinor,
  };

  static Sku? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String || name.trim().isEmpty) return null;
    final pack = json['pack'];
    final cost = json['cost'];
    final unit = json['unit'];
    return Sku(
      id: id,
      name: name,
      unit: unit is String && unit.trim().isNotEmpty ? unit : 'pcs',
      packSize: pack is int && pack >= 1 && pack <= maxQuantity ? pack : 1,
      costMinor: cost is int && cost >= 0 && cost <= maxUnitCostMinor
          ? cost
          : 0,
    );
  }
}

/// What a log line records.
enum LogKind {
  /// Units sold that day.
  sold('sold'),

  /// Units that came in that day (the beat delivery, a top-up).
  received('received'),

  /// A shelf count: the stock left at the **close** of that day. It replaces
  /// whatever the log had worked out, and anything sold or received on the
  /// same day is taken to be already inside it.
  counted('counted');

  const LogKind(this.code);
  final String code;

  static LogKind? fromCode(String? code) {
    for (final k in LogKind.values) {
      if (k.code == code) return k;
    }
    return null;
  }
}

/// One line of the daily stock log.
class LogEntry {
  const LogEntry({
    required this.id,
    required this.skuId,
    required this.day,
    required this.kind,
    required this.qty,
  });

  final String id;
  final String skuId;
  final Day day;
  final LogKind kind;
  final int qty;

  Map<String, Object?> toJson() => {
    'id': id,
    'sku': skuId,
    'day': isoDay(day),
    'kind': kind.code,
    'qty': qty,
  };

  static LogEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final sku = json['sku'];
    final dayText = json['day'];
    final kind = LogKind.fromCode(json['kind'] as String?);
    final qty = json['qty'];
    if (id is! String || sku is! String || dayText is! String) return null;
    final day = parseIsoDay(dayText);
    if (day == null || kind == null) return null;
    if (qty is! int || qty < 0 || qty > maxQuantity) return null;
    return LogEntry(id: id, skuId: sku, day: day, kind: kind, qty: qty);
  }
}

/// When the distributor comes, how long the goods take, and how the buy list
/// reads the past.
class BeatSettings {
  const BeatSettings({
    required this.beatAnchor,
    this.beatEveryDays = 7,
    this.leadTimeDays = 1,
    this.safetyDays = 2,
    this.windowDays = 28,
    this.overstockBeats = 4,
  });

  /// Any one day the salesman came (or will come). Every later beat is this
  /// day plus a whole number of [beatEveryDays].
  final Day beatAnchor;

  /// Days between beats: 7 for a weekly beat, 14 for a fortnightly run.
  final int beatEveryDays;

  /// Days from placing the order on the beat to the goods being on the
  /// shelf. 0 when the van delivers on the spot.
  final int leadTimeDays;

  /// Extra days of stock to hold on top, for a busy week or a late van.
  final int safetyDays;

  /// How many recent days of sales the daily rate is taken from.
  final int windowDays;

  /// An item holding more than this many beats' worth of stock is flagged
  /// as overstocked.
  final int overstockBeats;

  static const int maxDays = 365;

  /// Whether every field is inside the range the screens allow. A stored
  /// document that fails this is replaced by defaults rather than trusted.
  bool get isValid =>
      beatEveryDays >= 1 &&
      beatEveryDays <= 90 &&
      leadTimeDays >= 0 &&
      leadTimeDays <= 60 &&
      safetyDays >= 0 &&
      safetyDays <= 60 &&
      windowDays >= 1 &&
      windowDays <= maxDays &&
      overstockBeats >= 1 &&
      overstockBeats <= 52;

  BeatSettings copyWith({
    Day? beatAnchor,
    int? beatEveryDays,
    int? leadTimeDays,
    int? safetyDays,
    int? windowDays,
    int? overstockBeats,
  }) => BeatSettings(
    beatAnchor: beatAnchor ?? this.beatAnchor,
    beatEveryDays: beatEveryDays ?? this.beatEveryDays,
    leadTimeDays: leadTimeDays ?? this.leadTimeDays,
    safetyDays: safetyDays ?? this.safetyDays,
    windowDays: windowDays ?? this.windowDays,
    overstockBeats: overstockBeats ?? this.overstockBeats,
  );

  Map<String, Object?> toJson() => {
    'anchor': isoDay(beatAnchor),
    'every': beatEveryDays,
    'lead': leadTimeDays,
    'safety': safetyDays,
    'window': windowDays,
    'overstock': overstockBeats,
  };

  static BeatSettings fromJson(Object? json, Day fallbackAnchor) {
    final defaults = BeatSettings(beatAnchor: fallbackAnchor);
    if (json is! Map) return defaults;
    int pick(String key, int fallback) {
      final v = json[key];
      return v is int ? v : fallback;
    }

    final anchorText = json['anchor'];
    final s = BeatSettings(
      beatAnchor:
          (anchorText is String ? parseIsoDay(anchorText) : null) ??
          fallbackAnchor,
      beatEveryDays: pick('every', defaults.beatEveryDays),
      leadTimeDays: pick('lead', defaults.leadTimeDays),
      safetyDays: pick('safety', defaults.safetyDays),
      windowDays: pick('window', defaults.windowDays),
      overstockBeats: pick('overstock', defaults.overstockBeats),
    );
    return s.isValid ? s : defaults;
  }
}

/// Everything the app keeps.
class Shop {
  const Shop({
    required this.settings,
    this.name = '',
    this.currency = Currency.inr,
    this.skus = const [],
    this.entries = const [],
  });

  factory Shop.empty(Day today) =>
      Shop(settings: BeatSettings(beatAnchor: today));

  final String name;
  final Currency currency;
  final List<Sku> skus;

  /// In the order they were written. Order matters only for two counts of
  /// the same item on the same day: the later one wins.
  final List<LogEntry> entries;
  final BeatSettings settings;

  Sku? skuById(String id) {
    for (final s in skus) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Finds an item by name, ignoring case and spacing, so "parle g" and
  /// "Parle  G" are one item.
  Sku? skuByName(String name) {
    final key = normaliseName(name);
    for (final s in skus) {
      if (normaliseName(s.name) == key) return s;
    }
    return null;
  }

  List<LogEntry> entriesFor(String skuId) =>
      entries.where((e) => e.skuId == skuId).toList();

  List<LogEntry> entriesOn(Day day) =>
      entries.where((e) => e.day == day).toList();

  Shop copyWith({
    String? name,
    Currency? currency,
    List<Sku>? skus,
    List<LogEntry>? entries,
    BeatSettings? settings,
  }) => Shop(
    name: name ?? this.name,
    currency: currency ?? this.currency,
    skus: skus ?? this.skus,
    entries: entries ?? this.entries,
    settings: settings ?? this.settings,
  );

  /// Adds [sku], or replaces the item with the same id.
  Shop withSku(Sku sku) {
    final i = skus.indexWhere((s) => s.id == sku.id);
    final next = [...skus];
    if (i < 0) {
      next.add(sku);
    } else {
      next[i] = sku;
    }
    return copyWith(skus: next);
  }

  /// Removes an item and every log line about it.
  Shop withoutSku(String skuId) => copyWith(
    skus: skus.where((s) => s.id != skuId).toList(),
    entries: entries.where((e) => e.skuId != skuId).toList(),
  );

  Shop withEntries(Iterable<LogEntry> added) =>
      copyWith(entries: [...entries, ...added]);

  Shop withoutEntry(String entryId) =>
      copyWith(entries: entries.where((e) => e.id != entryId).toList());

  Map<String, Object?> toJson() => {
    'version': 1,
    'name': name,
    'currency': currency.code,
    'settings': settings.toJson(),
    'skus': [for (final s in skus) s.toJson()],
    'entries': [for (final e in entries) e.toJson()],
  };

  /// Reads a stored shop. Lines that do not parse, or that point at an item
  /// that no longer exists, are dropped rather than failing the whole file.
  static Shop fromJson(Object? json, Day today) {
    if (json is! Map) throw const FormatException('not a shop document');
    final skus = <Sku>[];
    final seen = <String>{};
    for (final raw in (json['skus'] as List?) ?? const []) {
      final s = Sku.fromJson(raw);
      if (s != null && seen.add(s.id)) skus.add(s);
    }
    final entries = <LogEntry>[];
    for (final raw in (json['entries'] as List?) ?? const []) {
      final e = LogEntry.fromJson(raw);
      if (e != null && seen.contains(e.skuId)) entries.add(e);
    }
    final name = json['name'];
    return Shop(
      name: name is String ? name : '',
      currency: Currency.fromCode(json['currency'] as String?),
      settings: BeatSettings.fromJson(json['settings'], today),
      skus: skus,
      entries: entries,
    );
  }
}

/// Lower case, single spaces, trimmed.
String normaliseName(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
