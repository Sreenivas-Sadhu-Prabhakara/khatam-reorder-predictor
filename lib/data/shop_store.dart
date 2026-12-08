import 'package:flutter/foundation.dart';

import '../domain/days.dart';
import '../domain/log_import.dart';
import '../domain/money.dart';
import '../domain/reorder.dart';
import '../domain/shop.dart';
import 'sample_shop.dart';
import 'shop_repository.dart';

/// Holds the shop the app is showing and writes every change straight to
/// the phone. All the arithmetic lives in `lib/domain/`; this class only
/// decides when to save and where ids come from.
class ShopStore extends ChangeNotifier {
  ShopStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _shop = _repository.load(today);
  }

  final ShopRepository _repository;
  final DateTime Function() _clock;
  late Shop _shop;

  Shop get shop => _shop;
  Day get today => dayOf(_clock());
  ReorderPlan get plan => planShop(_shop, today);
  bool get isPersistent => _repository.isPersistent;

  String? _saveError;

  /// Set when the last change could not be stored, so the screen can say so
  /// instead of pretending the log is safe.
  String? get saveError => _saveError;

  int _sequence = 0;
  String _newId(String prefix) {
    _sequence++;
    final stamp = _clock().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Shop next) async {
    _shop = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This device would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  /// Adds a new item. Returns null if the name is blank or already taken.
  Future<Sku?> addSku({
    required String name,
    String unit = 'pcs',
    int packSize = 1,
    int costMinor = 0,
  }) async {
    if (name.trim().isEmpty || _shop.skuByName(name) != null) return null;
    final sku = Sku(
      id: _newId('s'),
      name: name.trim(),
      unit: unit.trim().isEmpty ? 'pcs' : unit.trim(),
      packSize: packSize < 1 ? 1 : packSize,
      costMinor: costMinor < 0 ? 0 : costMinor,
    );
    await _commit(_shop.withSku(sku));
    return sku;
  }

  /// Saves edits to an item. Returns false if the new name clashes with
  /// another item.
  Future<bool> updateSku(Sku sku) async {
    final clash = _shop.skuByName(sku.name);
    if (sku.name.trim().isEmpty || (clash != null && clash.id != sku.id)) {
      return false;
    }
    await _commit(_shop.withSku(sku.copyWith(name: sku.name.trim())));
    return true;
  }

  Future<void> deleteSku(String id) => _commit(_shop.withoutSku(id));

  /// Writes one log line. Refuses unknown items and future dates.
  Future<LogEntry?> log({
    required String skuId,
    required Day day,
    required LogKind kind,
    required int qty,
  }) async {
    if (_shop.skuById(skuId) == null || day > today || qty < 0) return null;
    final entry = LogEntry(
      id: _newId('e'),
      skuId: skuId,
      day: day,
      kind: kind,
      qty: qty,
    );
    await _commit(_shop.withEntries([entry]));
    return entry;
  }

  Future<void> deleteEntry(String id) => _commit(_shop.withoutEntry(id));

  /// Adds every pasted item that is not already in the list. Returns how many
  /// were new.
  Future<int> importItems(List<ItemRow> rows) async {
    var next = _shop;
    var added = 0;
    for (final r in rows) {
      if (next.skuByName(r.name) != null) continue;
      next = next.withSku(
        Sku(
          id: _newId('s'),
          name: r.name.trim(),
          unit: r.unit,
          packSize: r.packSize,
          costMinor: r.costMinor,
        ),
      );
      added++;
    }
    if (added > 0) await _commit(next);
    return added;
  }

  Future<void> importLog(List<LogRow> rows) => _commit(
    _shop.withEntries([
      for (final r in rows)
        LogEntry(
          id: _newId('e'),
          skuId: r.skuId,
          day: r.day,
          kind: r.kind,
          qty: r.qty,
        ),
    ]),
  );

  Future<void> setSettings(BeatSettings s) async {
    if (s.isValid) await _commit(_shop.copyWith(settings: s));
  }

  Future<void> setShopName(String name) =>
      _commit(_shop.copyWith(name: name.trim()));

  Future<void> setCurrency(Currency c) => _commit(_shop.copyWith(currency: c));

  /// Replaces whatever is here with the worked example.
  Future<void> loadSample() => _commit(sampleShop(today));

  /// Empties the app. There is no other copy, so the caller confirms first.
  Future<void> deleteEverything() async {
    await _repository.clear();
    _shop = Shop.empty(today);
    notifyListeners();
  }
}
