import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/flashcard.dart';
import '../providers/card_actions.dart';
import '../providers/database_providers.dart';
import '../theme/app_theme.dart';
import '../utils/root_import.dart';

/// Asks for a pasted list of roots, shows which it found, and puts them
/// in the queue (and in a new collection, if asked). Says how many it
/// added once done.
Future<void> showImportRoots(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final added = await showDialog<int>(
    context: context,
    builder: (_) => const _ImportRootsDialog(),
  );
  if (added == null || added == 0) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          'Added $added ${added == 1 ? 'root' : 'roots'} to your queue',
        ),
      ),
    );
}

class _ImportRootsDialog extends ConsumerStatefulWidget {
  const _ImportRootsDialog();

  @override
  ConsumerState<_ImportRootsDialog> createState() => _ImportRootsDialogState();
}

class _ImportRootsDialogState extends ConsumerState<_ImportRootsDialog> {
  final _list = TextEditingController();
  final _name = TextEditingController();
  bool _saveAsCollection = false;
  bool _working = false;

  @override
  void dispose() {
    _list.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Queues the roots (and files them), then closes with how many. The
  /// work is done before closing: [CardActions] refreshes providers through
  /// this dialog's `ref`, which stops working once it's gone.
  Future<void> _import(List<Flashcard> roots) async {
    setState(() => _working = true);
    final actions = CardActions(ref);
    await actions.queueAll(roots);
    final name = _name.text.trim();
    if (_saveAsCollection && name.isNotEmpty) {
      final id = await actions.createCollection(name);
      await actions.addAllToCollection(id, roots);
    }
    if (mounted) Navigator.of(context).pop(roots.length);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final cards = ref.watch(allFlashcardsProvider).asData?.value ?? const [];
    final result = matchRoots(_list.text, cards);
    final roots = result.found;
    final named = !_saveAsCollection || _name.text.trim().isNotEmpty;

    return AlertDialog(
      title: const Text('Import roots'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _list,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(
                hintText: 'كتب، قول\nك ت ب\nمكتبة',
                hintTextDirection: TextDirection.rtl,
                helperText:
                    'One per line or separated by commas. '
                    'A word brings in its root.',
                helperMaxLines: 2,
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            if (_list.text.trim().isNotEmpty) ...[
              Text(
                'Found ${roots.length} ${roots.length == 1 ? 'root' : 'roots'}',
                style: TextStyle(
                  color: colors.deepGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (result.missing.isNotEmpty)
                Text(
                  'Not found: ${result.missing.join('، ')}',
                  style: TextStyle(color: colors.inkMuted),
                ),
            ],
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Save as a collection too'),
              value: _saveAsCollection,
              onChanged: (value) =>
                  setState(() => _saveAsCollection = value ?? false),
            ),
            if (_saveAsCollection)
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Collection name, e.g. Week 3',
                ),
                onChanged: (_) => setState(() {}),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _working ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: roots.isEmpty || !named || _working
              ? null
              : () => _import(roots),
          child: Text(
            roots.isEmpty ? 'Add to queue' : 'Add ${roots.length} to queue',
          ),
        ),
      ],
    );
  }
}
