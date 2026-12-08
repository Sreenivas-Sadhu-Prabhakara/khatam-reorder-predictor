/// Stock is counted in whole units of whatever the shop calls a unit for that
/// item — a packet, a bottle, a sachet, a kilo bag.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// The largest quantity one log line may hold. A shop counting a million
/// sachets in one line has mistyped, and the cap keeps quantity × days far
/// inside an `int`.
const int maxQuantity = 1000000;

/// Reads a typed quantity: `12`, `1,200`. Whole numbers only, zero allowed
/// (a count of zero is a real count), nothing above [maxQuantity].
int? parseQuantity(String raw) {
  final s = raw.trim().replaceAll(',', '');
  if (!RegExp(r'^\d{1,7}$').hasMatch(s)) return null;
  final n = int.parse(s);
  return n > maxQuantity ? null : n;
}

/// `a / b` rounded up, for non-negative [a] and positive [b].
int ceilDiv(int a, int b) => (a + b - 1) ~/ b;
