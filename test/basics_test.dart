import 'package:flutter_test/flutter_test.dart';
import 'package:khatam/domain/days.dart';
import 'package:khatam/domain/money.dart';
import 'package:khatam/domain/quantity.dart';

void main() {
  group('days', () {
    test('round-trips ISO dates and rejects impossible ones', () {
      final d = parseIsoDay('2026-12-08')!;
      expect(isoDay(d), '2026-12-08');
      expect(isoDay(d + 24), '2027-01-01');
      expect(parseIsoDay('2026-2-28'), isNotNull);
      expect(parseIsoDay('2026-02-30'), isNull);
      expect(parseIsoDay('2028-02-29'), isNotNull); // leap year
      expect(parseIsoDay('08/12/2026'), isNull);
      expect(parseIsoDay(''), isNull);
    });

    test('dayOf ignores the time of day', () {
      expect(
        dayOf(DateTime(2026, 12, 8, 23, 59)),
        dayOf(DateTime(2026, 12, 8, 0, 1)),
      );
      expect(dayOf(DateTime(2026, 12, 8)), parseIsoDay('2026-12-08'));
    });

    test('labels', () {
      final d = parseIsoDay('2026-12-08')!;
      expect(shortDay(d), 'Tue 8 Dec');
      expect(longDay(d), 'Tue 8 Dec 2026');
      expect(relativeDay(d, d), 'today');
      expect(relativeDay(d + 1, d), 'tomorrow');
      expect(relativeDay(d + 4, d), 'in 4 days');
      expect(relativeDay(d - 1, d), 'yesterday');
      expect(relativeDay(d - 3, d), '3 days ago');
    });
  });

  group('money', () {
    test('formats with Indian and western grouping', () {
      expect(formatMoney(12345600, Currency.inr), '₹1,23,456');
      expect(formatMoney(12345650, Currency.php), '₱123,456.50');
      expect(formatMoney(900, Currency.inr), '₹9');
      expect(formatMoney(0, Currency.inr), '₹0');
      expect(minorToDecimal(5), '0.05');
      expect(minorToInput(950), '9.50');
      expect(minorToInput(900), '9');
    });

    test('parses typed prices exactly', () {
      expect(parseMoney('9'), 900);
      expect(parseMoney('9.5'), 950);
      expect(parseMoney('₹1,200.25'), 120025);
      expect(parseMoney('₱ 8.05'), 805);
      expect(parseMoney('9.999'), isNull); // no silent rounding
      expect(parseMoney('-3'), isNull);
      expect(parseMoney('abc'), isNull);
      expect(parseMoney('1000001'), isNull); // over the per-unit cap
    });
  });

  group('quantity', () {
    test('whole numbers only, zero allowed, capped', () {
      expect(parseQuantity('12'), 12);
      expect(parseQuantity('1,200'), 1200);
      expect(parseQuantity('0'), 0);
      expect(parseQuantity('1.5'), isNull);
      expect(parseQuantity('-2'), isNull);
      expect(parseQuantity(''), isNull);
      expect(parseQuantity('1000001'), isNull);
    });

    test('ceilDiv', () {
      expect(ceilDiv(0, 24), 0);
      expect(ceilDiv(1, 24), 1);
      expect(ceilDiv(24, 24), 1);
      expect(ceilDiv(25, 24), 2);
    });
  });
}
