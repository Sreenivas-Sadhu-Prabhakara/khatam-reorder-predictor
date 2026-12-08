import 'package:flutter/material.dart';

/// A page for pasting many lines at once, checking them, and only then
/// importing. [check] returns the number of good lines and every error;
/// Import stays disabled until there are lines and no errors.
class PasteSheet extends StatefulWidget {
  const PasteSheet({
    required this.title,
    required this.help,
    required this.example,
    required this.check,
    required this.apply,
    super.key,
  });

  final String title;
  final String help;
  final String example;
  final (int, List<String>) Function(String text) check;
  final Future<String> Function(String text) apply;

  @override
  State<PasteSheet> createState() => _PasteSheetState();
}

class _PasteSheetState extends State<PasteSheet> {
  final _text = TextEditingController();
  int _good = 0;
  List<String> _errors = const [];

  void _recheck() {
    final (good, errors) = widget.check(_text.text);
    setState(() {
      _good = good;
      _errors = errors;
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final ready = _good > 0 && _errors.isEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.help),
            const SizedBox(height: 8),
            SelectableText(
              widget.example,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 6,
              maxLines: 14,
              decoration: const InputDecoration(labelText: 'Paste lines here'),
              onChanged: (_) => _recheck(),
            ),
            const SizedBox(height: 12),
            if (_errors.isNotEmpty)
              for (final e in _errors.take(20))
                Text(e, style: TextStyle(color: s.error)),
            if (_errors.length > 20)
              Text(
                '…and ${_errors.length - 20} more.',
                style: TextStyle(color: s.error),
              ),
            if (_errors.isEmpty && _good > 0)
              Text('$_good ${_good == 1 ? 'line' : 'lines'} ready.'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: ready
                  ? () async {
                      final message = await widget.apply(_text.text);
                      if (!context.mounted) return;
                      Navigator.of(context).pop(message);
                    }
                  : null,
              child: const Text('Import'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens [sheet] and shows whatever message it returns.
Future<void> openPasteSheet(BuildContext context, PasteSheet sheet) async {
  final message = await Navigator.of(
    context,
  ).push<String>(MaterialPageRoute(builder: (_) => sheet));
  if (message == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
