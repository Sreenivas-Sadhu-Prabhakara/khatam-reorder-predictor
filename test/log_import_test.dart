import 'package:flutter_test/flutter_test.dart';
import 'package:khatam/domain/days.dart';
import 'package:khatam/domain/log_import.dart';
import 'package:khatam/domain/shop.dart';

final Day today = parseIsoDay('2026-12-08')!;

void main() {
  final shop = Shop(
    settings: BeatSettings(beatAnchor: today),
    skus: const [
      Sku(id: 'b', name: 'Biscuits 70g'),
      Sku(id: 'm', name: 'Milk, toned 500ml'),
    ],
  );

  test('splitCsvLine honours quotes, tabs and semicolons', () {
    expect(splitCsvLine('a, b ,c'), ['a', 'b', 'c']);
    expect(splitCsvLine('"Milk, toned",2'), ['Milk, toned', '2']);
    expect(splitCsvLine('"say ""hi"""'), ['say "hi"']);
    expect(splitCsvLine('a\tb;c'), ['a', 'b', 'c']);
  });

  group('parseLog', () {
    test('reads sold by default and the other kinds by name', () {
      final r = parseLog(
        'date,item,qty,kind\n'
        '2026-12-07,biscuits 70G,12\n'
        '\n'
        '# a comment\n'
        '2026-12-08,"Milk, toned 500ml",24,Received\n'
        '2026-12-08,Biscuits 70g,30,counted\n',
        shop,
        today,
      );
      expect(r.errors, isEmpty);
      expect(r.ok, isTrue);
      expect(r.rows.map((x) => (x.skuId, x.kind, x.qty)), [
        ('b', LogKind.sold, 12),
        ('m', LogKind.received, 24),
        ('b', LogKind.counted, 30),
      ]);
      expect(r.rows.first.day, today - 1);
    });

    test('reports every bad line by number and imports none of them', () {
      final r = parseLog(
        '2026-12-07,Biscuits 70g,12\n'
        '07/12/2026,Biscuits 70g,1\n'
        '2026-12-09,Biscuits 70g,1\n'
        '2026-12-07,Biscuit,1\n'
        '2026-12-07,Biscuits 70g,1.5\n'
        '2026-12-07,Biscuits 70g,1,returned\n'
        '2026-12-07,Biscuits 70g\n',
        shop,
        today,
      );
      expect(r.errors, hasLength(6));
      expect(r.errors[0], startsWith('Line 2:'));
      expect(r.errors[1], contains('future'));
      expect(r.errors[2], contains('no item called "Biscuit"'));
      expect(r.errors[3], contains('whole number'));
      expect(r.errors[4], contains('sold, received or counted'));
      expect(r.errors[5], contains('expected date, item, quantity'));
      expect(r.ok, isFalse);
    });

    test('an empty paste is not ok', () {
      expect(parseLog('  \n', shop, today).ok, isFalse);
    });
  });

  group('parseItemList', () {
    test('only the name is required', () {
      final r = parseItemList(
        'name,pack,cost,unit\n'
        'Rice 5kg\n'
        'Coffee 3-in-1,30,7.50,sachet\n'
        'Sardines,,23.5\n',
      );
      expect(r.errors, isEmpty);
      expect(r.rows.map((x) => (x.name, x.packSize, x.costMinor, x.unit)), [
        ('Rice 5kg', 1, 0, 'pcs'),
        ('Coffee 3-in-1', 30, 750, 'sachet'),
        ('Sardines', 1, 2350, 'pcs'),
      ]);
    });

    test('bad pack sizes, prices and duplicates are reported', () {
      final r = parseItemList(
        'Rice,0\n'
        'Oil,6,12.345\n'
        'Soap\n'
        'soap\n'
        ',4\n',
      );
      expect(r.errors, hasLength(4));
      expect(r.errors[0], contains('pack size'));
      expect(r.errors[1], contains('cost'));
      expect(r.errors[2], contains('listed twice'));
      expect(r.errors[3], contains('name is missing'));
      expect(r.rows.map((x) => x.name), ['Soap']);
    });
  });
}
