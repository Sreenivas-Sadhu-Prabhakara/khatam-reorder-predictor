/// Reading pasted lines: an item list, or a sales log exported from a
/// billing app or typed up from the paper book.
///
/// Both parsers check every line and report every bad one by line number;
/// nothing is half-imported. The store applies a result only if [errors] is
/// empty.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'days.dart';
import 'money.dart';
import 'quantity.dart';
import 'shop.dart';

/// Splits one CSV line, honouring double quotes.
List<String> splitCsvLine(String line) {
  final cells = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quoted) {
      if (c == '"' && i + 1 < line.length && line[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',' || c == '\t' || c == ';') {
      cells.add(cell.toString().trim());
      cell.clear();
    } else {
      cell.write(c);
    }
  }
  cells.add(cell.toString().trim());
  return cells;
}

List<(int, List<String>)> _rows(String text) {
  final rows = <(int, List<String>)>[];
  final lines = text.split(RegExp(r'\r?\n'));
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].trim().isEmpty || lines[i].trim().startsWith('#')) continue;
    rows.add((i + 1, splitCsvLine(lines[i])));
  }
  return rows;
}

/// One item from a pasted item list, not yet given an id.
class ItemRow {
  const ItemRow({
    required this.name,
    required this.packSize,
    required this.costMinor,
    required this.unit,
  });
  final String name;
  final int packSize;
  final int costMinor;
  final String unit;
}

class ImportResult<T> {
  const ImportResult(this.rows, this.errors);
  final List<T> rows;
  final List<String> errors;
  bool get ok => errors.isEmpty && rows.isNotEmpty;
}

/// Reads `name, pack size, cost price, unit` — only the name is required.
/// A first line starting with `name` or `item` is taken as a header.
ImportResult<ItemRow> parseItemList(String text) {
  final rows = <ItemRow>[];
  final errors = <String>[];
  final seen = <String>{};
  final all = _rows(text);
  for (final (line, cells) in all) {
    final first = cells[0].toLowerCase();
    if (line == all.first.$1 && (first == 'name' || first == 'item')) {
      continue;
    }
    final name = cells[0];
    if (name.isEmpty) {
      errors.add('Line $line: the item name is missing.');
      continue;
    }
    if (!seen.add(normaliseName(name))) {
      errors.add('Line $line: "$name" is listed twice.');
      continue;
    }
    var pack = 1;
    if (cells.length > 1 && cells[1].isNotEmpty) {
      final p = parseQuantity(cells[1]);
      if (p == null || p < 1) {
        errors.add(
          'Line $line: pack size "${cells[1]}" is not a whole number of 1 or more.',
        );
        continue;
      }
      pack = p;
    }
    var cost = 0;
    if (cells.length > 2 && cells[2].isNotEmpty) {
      final c = parseMoney(cells[2]);
      if (c == null) {
        errors.add(
          'Line $line: cost "${cells[2]}" is not a price like 12 or 12.50.',
        );
        continue;
      }
      cost = c;
    }
    final unit = cells.length > 3 && cells[3].isNotEmpty ? cells[3] : 'pcs';
    rows.add(ItemRow(name: name, packSize: pack, costMinor: cost, unit: unit));
  }
  return ImportResult(rows, errors);
}

/// One log line from a paste, resolved to an existing item.
class LogRow {
  const LogRow({
    required this.skuId,
    required this.day,
    required this.kind,
    required this.qty,
  });
  final String skuId;
  final Day day;
  final LogKind kind;
  final int qty;
}

/// Reads `date, item, quantity[, kind]` where date is `YYYY-MM-DD` and kind
/// is `sold` (the default), `received` or `counted`. Every item must already
/// be in [shop] — a typo must not quietly become a new item with no stock.
/// Lines dated after [today] are refused: the log records what happened.
ImportResult<LogRow> parseLog(String text, Shop shop, Day today) {
  final rows = <LogRow>[];
  final errors = <String>[];
  final all = _rows(text);
  for (final (line, cells) in all) {
    if (line == all.first.$1 && cells[0].toLowerCase() == 'date') continue;
    if (cells.length < 3) {
      errors.add('Line $line: expected date, item, quantity.');
      continue;
    }
    final day = parseIsoDay(cells[0]);
    if (day == null) {
      errors.add('Line $line: "${cells[0]}" is not a date like 2026-12-08.');
      continue;
    }
    if (day > today) {
      errors.add('Line $line: ${cells[0]} is in the future.');
      continue;
    }
    final sku = shop.skuByName(cells[1]);
    if (sku == null) {
      errors.add('Line $line: no item called "${cells[1]}" — add it first.');
      continue;
    }
    final qty = parseQuantity(cells[2]);
    if (qty == null) {
      errors.add('Line $line: quantity "${cells[2]}" is not a whole number.');
      continue;
    }
    var kind = LogKind.sold;
    if (cells.length > 3 && cells[3].isNotEmpty) {
      final k = LogKind.fromCode(cells[3].toLowerCase());
      if (k == null) {
        errors.add(
          'Line $line: kind "${cells[3]}" must be sold, received or counted.',
        );
        continue;
      }
      kind = k;
    }
    rows.add(LogRow(skuId: sku.id, day: day, kind: kind, qty: qty));
  }
  return ImportResult(rows, errors);
}
