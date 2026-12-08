import 'package:flutter/material.dart';

import '../domain/days.dart';
import '../domain/log_import.dart';
import '../domain/quantity.dart';
import '../domain/shop.dart';
import 'app_scope.dart';
import 'paste_sheet.dart';

/// The daily stock log: what sold, what came in, what the shelf count said.
class LogScreen extends StatefulWidget {
  const LogScreen({super.key});

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  Day? _day; // null = follow today
  String? _skuId;
  LogKind _kind = LogKind.sold;
  final _qty = TextEditingController();
  final _itemField = TextEditingController();

  @override
  void dispose() {
    _qty.dispose();
    _itemField.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final store = ShopScope.read(context);
    final qty = parseQuantity(_qty.text);
    final skuId = _skuId;
    if (qty == null || skuId == null) return;
    final saved = await store.log(
      skuId: skuId,
      day: _day ?? store.today,
      kind: _kind,
      qty: qty,
    );
    if (saved == null || !mounted) return;
    _qty.clear();
    setState(() {});
  }

  void _pasteLog() {
    final store = ShopScope.read(context);
    openPasteSheet(
      context,
      PasteSheet(
        title: 'Paste a sales log',
        help:
            'One line each: date, item, quantity, and optionally received or '
            'counted (sold is the default). Items must already be on the '
            'Items tab. Comma, tab or semicolon separated.',
        example:
            'date,item,qty,kind\n'
            '${isoDay(store.today)},Biscuits 70g,12\n'
            '${isoDay(store.today)},Biscuits 70g,48,received',
        check: (text) {
          final r = parseLog(text, store.shop, store.today);
          return (r.rows.length, r.errors);
        },
        apply: (text) async {
          final r = parseLog(text, store.shop, store.today);
          await store.importLog(r.rows);
          return 'Added ${r.rows.length} log lines.';
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ShopScope.of(context);
    final shop = store.shop;
    final today = store.today;
    final day = _day ?? today;
    final lines = shop.entriesOn(day).reversed.toList();
    final qtyOk = parseQuantity(_qty.text) != null;
    final skuOk = _skuId != null && shop.skuById(_skuId!) != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily log'),
        actions: [
          TextButton.icon(
            onPressed: shop.skus.isEmpty ? null : _pasteLog,
            icon: const Icon(Icons.content_paste),
            label: const Text('Paste'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous day',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _day = day - 1),
                ),
                Expanded(
                  child: Text(
                    '${shortDay(day)} · ${relativeDay(day, today)}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Next day',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: day >= today
                      ? null
                      : () => setState(
                          () => _day = day + 1 == today ? null : day + 1,
                        ),
                ),
              ],
            ),
            if (shop.skus.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('Add items on the Items tab before logging.'),
              )
            else ...[
              const SizedBox(height: 8),
              DropdownMenu<String>(
                controller: _itemField,
                expandedInsets: EdgeInsets.zero,
                label: const Text('Item'),
                enableFilter: true,
                requestFocusOnTap: true,
                onSelected: (id) => setState(() => _skuId = id),
                dropdownMenuEntries: [
                  for (final s
                      in [...shop.skus]..sort(
                        (a, b) => a.name.toLowerCase().compareTo(
                          b.name.toLowerCase(),
                        ),
                      ))
                    DropdownMenuEntry(value: s.id, label: s.name),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<LogKind>(
                segments: const [
                  ButtonSegment(value: LogKind.sold, label: Text('Sold')),
                  ButtonSegment(
                    value: LogKind.received,
                    label: Text('Received'),
                  ),
                  ButtonSegment(value: LogKind.counted, label: Text('Counted')),
                ],
                selected: {_kind},
                onSelectionChanged: (k) => setState(() => _kind = k.first),
              ),
              const SizedBox(height: 4),
              Text(switch (_kind) {
                LogKind.sold => 'Units sold on this day.',
                LogKind.received => 'Units that came in on this day.',
                LogKind.counted =>
                  'Units on the shelf at closing. Replaces what the log '
                      'worked out; same-day sales are taken as inside it.',
              }, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              TextField(
                controller: _qty,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Quantity',
                  errorText: _qty.text.isEmpty || qtyOk
                      ? null
                      : 'A whole number, like 12',
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _add(),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: qtyOk && skuOk ? _add : null,
                child: const Text('Add to log'),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              lines.isEmpty
                  ? 'Nothing logged on this day.'
                  : '${lines.length} ${lines.length == 1 ? 'line' : 'lines'} '
                        'on this day',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final e in lines)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(shop.skuById(e.skuId)?.name ?? '?'),
                subtitle: Text('${e.kind.code} ${e.qty}'),
                trailing: IconButton(
                  tooltip: 'Delete this line',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => store.deleteEntry(e.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
