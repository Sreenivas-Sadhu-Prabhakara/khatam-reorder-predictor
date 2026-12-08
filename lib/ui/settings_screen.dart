import 'package:flutter/material.dart';

import '../domain/days.dart';
import '../domain/money.dart';
import '../domain/reorder.dart';
import '../domain/shop.dart';
import 'app_scope.dart';

/// When the distributor comes and how the list reads the log.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _pickBeatDay(BuildContext context) async {
    final store = ShopScope.read(context);
    final today = store.today;
    final s = store.shop.settings;
    final picked = await showDatePicker(
      context: context,
      helpText: 'A day the salesman comes',
      initialDate: dateOf(nextBeat(today, s)),
      firstDate: dateOf(today - 365),
      lastDate: dateOf(today + 365),
    );
    if (picked == null) return;
    await store.setSettings(s.copyWith(beatAnchor: dayOf(picked)));
  }

  Future<void> _deleteEverything(BuildContext context) async {
    final store = ShopScope.read(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete every item and the whole log?'),
        content: const Text(
          'There is no copy anywhere else. Copy the CSV from the buy list '
          'first if you want to keep anything.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (sure == true) await store.deleteEverything();
  }

  @override
  Widget build(BuildContext context) {
    final store = ShopScope.of(context);
    final shop = store.shop;
    final s = shop.settings;
    final t = Theme.of(context).textTheme;
    final beat = nextBeat(store.today, s);

    void set(BeatSettings next) => store.setSettings(next);

    return Scaffold(
      appBar: AppBar(title: const Text('Beat and settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _ShopNameField(initial: shop.name),
            const SizedBox(height: 12),
            SegmentedButton<Currency>(
              segments: const [
                ButtonSegment(value: Currency.inr, label: Text('₹ Rupee')),
                ButtonSegment(value: Currency.php, label: Text('₱ Peso')),
              ],
              selected: {shop.currency},
              onSelectionChanged: (c) => store.setCurrency(c.first),
            ),
            const SizedBox(height: 20),
            Text('The beat', style: t.titleMedium),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Next beat: ${longDay(beat)}'),
              subtitle: const Text('Tap to pick any day the salesman comes'),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () => _pickBeatDay(context),
            ),
            _Stepper(
              label: 'Days between beats',
              help: '7 for a weekly beat, 14 for fortnightly',
              value: s.beatEveryDays,
              min: 1,
              max: 90,
              onChanged: (v) => set(s.copyWith(beatEveryDays: v)),
            ),
            _Stepper(
              label: 'Lead time (days)',
              help: 'From order to goods on the shelf; 0 if the van delivers',
              value: s.leadTimeDays,
              min: 0,
              max: 60,
              onChanged: (v) => set(s.copyWith(leadTimeDays: v)),
            ),
            _Stepper(
              label: 'Safety days',
              help: 'Extra stock for a busy week or a late van',
              value: s.safetyDays,
              min: 0,
              max: 60,
              onChanged: (v) => set(s.copyWith(safetyDays: v)),
            ),
            const SizedBox(height: 12),
            Text('How the list reads the log', style: t.titleMedium),
            _Stepper(
              label: 'Sales window (days)',
              help: 'The daily rate is the average over this many recent days',
              value: s.windowDays,
              min: 1,
              max: BeatSettings.maxDays,
              onChanged: (v) => set(s.copyWith(windowDays: v)),
            ),
            _Stepper(
              label: 'Overstock after (beats)',
              help: 'Flag items holding more than this many beats of stock',
              value: s.overstockBeats,
              min: 1,
              max: 52,
              onChanged: (v) => set(s.copyWith(overstockBeats: v)),
            ),
            const SizedBox(height: 20),
            Text('Data', style: t.titleMedium),
            const SizedBox(height: 4),
            Text(
              store.isPersistent
                  ? 'Everything is kept on this device only. There is no '
                        'account, no cloud backup and no sync.'
                  : 'This device gave the app no storage: nothing is kept '
                        'after closing.',
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => store.loadSample(),
              child: const Text('Replace with the example shop'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => _deleteEverything(context),
              child: const Text('Delete everything'),
            ),
            const SizedBox(height: 24),
            Text('What this app does not do', style: t.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'It does not forecast. The daily rate is a plain average of the '
              'sales you logged, so festivals, promotions and days the shelf '
              'stood empty are not adjusted for — a fast mover that kept '
              'running out will look slower than it is. It does not track '
              'orders already placed, expiry dates, or several distributors '
              'with different beats. It never sends an order: you copy the '
              'list and give it to the salesman yourself.',
            ),
          ],
        ),
      ),
    );
  }
}

class _ShopNameField extends StatefulWidget {
  const _ShopNameField({required this.initial});
  final String initial;

  @override
  State<_ShopNameField> createState() => _ShopNameFieldState();
}

class _ShopNameFieldState extends State<_ShopNameField> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void didUpdateWidget(_ShopNameField old) {
    super.didUpdateWidget(old);
    // Follow a reset or the example shop, but never fight the typist.
    if (widget.initial != old.initial && widget.initial != _c.text.trim()) {
      _c.text = widget.initial;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    decoration: const InputDecoration(
      labelText: 'Shop name (printed on the list)',
    ),
    onChanged: (v) => ShopScope.read(context).setShopName(v),
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.help,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String help;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(help),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Less $label',
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          SizedBox(
            width: 36,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'More $label',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}
