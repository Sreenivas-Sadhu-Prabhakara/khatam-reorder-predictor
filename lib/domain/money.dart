/// Money for the buy list's cost estimate.
///
/// Every amount is a whole number of **minor units** in an `int` — paise for
/// rupees, centavos for pesos — so multiplying a cost price by an order
/// quantity and adding up a long list can never drift by a fraction.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

enum Currency {
  inr('INR', '₹', indianGrouping: true),
  php('PHP', '₱', indianGrouping: false);

  const Currency(this.code, this.symbol, {required this.indianGrouping});

  final String code;
  final String symbol;

  /// `12,34,567` (India) rather than `1,234,567`.
  final bool indianGrouping;

  static Currency fromCode(String? code) =>
      Currency.values.firstWhere((c) => c.code == code, orElse: () => inr);
}

/// The largest cost price one unit may have: 10,00,000.00 in minor units.
/// Anything bigger is a slipped finger, and the cap keeps price × quantity
/// far inside an `int`.
const int maxUnitCostMinor = 100000000;

String _group(String digits, bool indian) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  final rest = digits.substring(0, digits.length - 3);
  final size = indian ? 2 : 3;
  final parts = <String>[];
  var end = rest.length;
  while (end > size) {
    parts.insert(0, rest.substring(end - size, end));
    end -= size;
  }
  parts.insert(0, rest.substring(0, end));
  return '${parts.join(',')},$last3';
}

/// `₹1,23,456` or `₱1,234.50` — paise or centavos shown only when non-zero.
String formatMoney(int minor, Currency currency, {bool withSymbol = true}) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = _group('${abs ~/ 100}', currency.indianGrouping);
  final frac = abs % 100;
  final tail = frac == 0 ? '' : '.${frac.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}${withSymbol ? currency.symbol : ''}$major$tail';
}

/// `200.00` — plain decimal for CSV, which a spreadsheet reads as a number.
String minorToDecimal(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  return '${negative ? '-' : ''}${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// `200` or `200.5` for an edit field; reads back through [parseMoney].
String minorToInput(int minor) {
  if (minor % 100 == 0) return '${minor ~/ 100}';
  return minorToDecimal(minor);
}

/// Reads a typed price such as `200`, `1,200`, `₹12.50` or `₱8.5` into minor
/// units. Returns null for anything that is not a non-negative amount with at
/// most two decimals, or that exceeds [maxUnitCostMinor]. A longer fraction is
/// rejected rather than silently rounded.
int? parseMoney(String raw) {
  var s = raw.trim().replaceAll(',', '');
  for (final c in Currency.values) {
    if (s.startsWith(c.symbol)) s = s.substring(c.symbol.length).trim();
  }
  if (s.isEmpty) return null;
  final m = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final frac = m.group(2) == null ? 0 : int.parse(m.group(2)!.padRight(2, '0'));
  final value = int.parse(m.group(1)!) * 100 + frac;
  return value > maxUnitCostMinor ? null : value;
}
