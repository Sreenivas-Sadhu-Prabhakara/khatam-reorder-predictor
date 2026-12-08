import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/days.dart';
import '../domain/shop.dart';

/// Reads and writes the whole shop — items, log, settings — as one JSON
/// document in the phone's own storage.
///
/// A few hundred items and a few months of daily lines is well under a
/// megabyte; there is nothing a database engine would add here.
/// There is no server and no sync. Nothing in this class opens a socket.
class ShopRepository {
  ShopRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone (or browser) that will not hand over storage. The app still
  /// works out the buy list; it just cannot keep anything, and says so.
  ShopRepository.unavailable() : _prefs = null;

  static const String storageKey = 'khatam.shop.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// A missing or unreadable document comes back as an empty shop, because a
  /// shopkeeper opening the app before the beat cannot act on a parse error.
  Shop load(Day today) {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Shop.empty(today);
    try {
      return Shop.fromJson(jsonDecode(raw), today);
    } on FormatException {
      return Shop.empty(today);
    } on TypeError {
      return Shop.empty(today);
    }
  }

  /// Returns false if the platform refused to store it.
  Future<bool> save(Shop shop) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(shop.toJson()));
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
