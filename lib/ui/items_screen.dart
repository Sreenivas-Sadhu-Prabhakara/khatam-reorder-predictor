import 'package:flutter/material.dart';

import '../domain/log_import.dart';
import '../domain/money.dart';
import '../domain/quantity.dart';
import '../domain/reorder.dart';
import '../domain/shop.dart';
import 'app_scope.dart';
import 'paste_sheet.dart';

/// The items the shop restocks, with their pack size and cost price.
class ItemsScreen extends StatelessWidget {
  const ItemsScreen({super.key});

  void _pasteItems(BuildContext context) {
    final store = ShopScope.read(context);
    openPasteSheet(
      context,
      PasteSheet(
        title: 'Paste an item list',
        help:
            'One item per line: name, pack size, cost price per unit, unit. '
            'Only the name is required. Items already in the list are '
            'skipped.',
        example:
            'name,pack,cost,unit\n'
            'Biscuits 70g,24,9,pcs\n'
            'Toned milk 500ml,12,27,pouch',
        check: (text) {
          final r = parseItemList(text);
          return (r.rows.length, r.errors);
        },
        apply: (text) async {
          final added = await store.importItems(parseItemList(text).rows);
          return 'Added $added new ${added == 1 ? 'item' : 'items'}.';
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ShopScope.of(context);
    final shop = store.shop;
    final skus = [...shop.skus]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Scaffold(
      appBar: AppBar(
        title: Text('Items (${skus.length})'),
        actions: [
          TextButton.icon(
            onPressed: () => _pasteItems(context),
            icon: const Icon(Icons.content_paste),
            label: const Text('Paste'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showItemDialog(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
      body: SafeArea(
        child: skus.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No items yet. Add the ones you restock on the beat, one at '
                  'a time or by pasting a list.',
                ),
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  for (final s in skus)
                    ListTile(
                      title: Text(s.name),
                      subtitle: Text(
                        [
                          s.packSize == 1
                              ? 'sold singly'
                              : 'pack of ${s.packSize}',
                          s.costMinor == 0
                              ? 'no cost price'
                              : '${formatMoney(s.costMinor, shop.currency)} '
                                    'per ${s.unit}',
                        ].join(' · '),
                      ),
                      trailing: Text(
                        '${stockOnHand(shop.entriesFor(s.id), store.today).onHand} '
                        '${s.unit}',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      onTap: () => showItemDialog(context, s),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Adds a new item (when [sku] is null) or edits one.
Future<void> showItemDialog(BuildContext context, Sku? sku) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ItemDialog(sku: sku),
  );
}

class _ItemDialog extends StatefulWidget {
  const _ItemDialog({required this.sku});
  final Sku? sku;

  @override
  State<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<_ItemDialog> {
  late final _name = TextEditingController(text: widget.sku?.name ?? '');
  late final _unit = TextEditingController(text: widget.sku?.unit ?? 'pcs');
  late final _pack = TextEditingController(
    text: '${widget.sku?.packSize ?? 1}',
  );
  late final _cost = TextEditingController(
    text: (widget.sku?.costMinor ?? 0) == 0
        ? ''
        : minorToInput(widget.sku!.costMinor),
  );
  String? _nameError;

  @override
  void dispose() {
    for (final c in [_name, _unit, _pack, _cost]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _packValue {
    final p = parseQuantity(_pack.text);
    return p == null || p < 1 ? null : p;
  }

  int? get _costValue => _cost.text.trim().isEmpty ? 0 : parseMoney(_cost.text);

  Future<void> _save() async {
    final store = ShopScope.read(context);
    final pack = _packValue;
    final cost = _costValue;
    if (_name.text.trim().isEmpty || pack == null || cost == null) return;
    final existing = widget.sku;
    final ok = existing == null
        ? await store.addSku(
                name: _name.text,
                unit: _unit.text,
                packSize: pack,
                costMinor: cost,
              ) !=
              null
        : await store.updateSku(
            existing.copyWith(
              name: _name.text,
              unit: _unit.text.trim().isEmpty ? 'pcs' : _unit.text.trim(),
              packSize: pack,
              costMinor: cost,
            ),
          );
    if (!mounted) return;
    if (!ok) {
      setState(() => _nameError = 'There is already an item with this name.');
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final store = ShopScope.read(context);
    final nav = Navigator.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${widget.sku!.name}?'),
        content: const Text(
          'Its whole log goes with it. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await store.deleteSku(widget.sku!.id);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final canSave =
        _name.text.trim().isNotEmpty &&
        _packValue != null &&
        _costValue != null;
    return AlertDialog(
      title: Text(widget.sku == null ? 'Add item' : 'Edit item'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: widget.sku == null,
              decoration: InputDecoration(
                labelText: 'Name',
                errorText: _nameError,
              ),
              onChanged: (_) => setState(() => _nameError = null),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _unit,
              decoration: const InputDecoration(
                labelText: 'Unit (pcs, packet, bottle)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pack,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Units per distributor pack',
                errorText: _packValue == null ? '1 or more' : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cost,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Cost price per unit (optional)',
                errorText: _costValue == null ? 'A price like 9 or 9.50' : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.sku != null)
          TextButton(onPressed: _delete, child: const Text('Delete')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: canSave ? _save : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
