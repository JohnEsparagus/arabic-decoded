import '../models/flashcard.dart';
import 'arabic_normalize.dart';

/// What a pasted list of roots came to: the root cards it names, in the
/// order given and each once, and the entries that matched nothing.
typedef RootImport = ({List<Flashcard> found, List<String> missing});

/// Matches a pasted list against the app's roots.
///
/// Entries are split by new lines, commas (Arabic or Latin) and
/// semicolons. Each can be written however is natural: كتب, ك ت ب, with
/// any hamza spelling (أمر, ءمر). Spaces separate entries too, unless
/// they only separate letters, as in ك ت ب. An entry that is a word the
/// app teaches, not a root, counts as its root: مكتبة brings in ك ت ب.
RootImport matchRoots(String text, List<Flashcard> cards) {
  final roots = <String, Flashcard>{};
  final words = <String, String>{};
  for (final card in cards) {
    if (card.kind == CardKind.root) {
      roots.putIfAbsent(_key(card.arabicWord), () => card);
    } else if (card.kind == CardKind.word && card.rootKey != null) {
      words.putIfAbsent(_key(card.arabicWord), () => card.rootKey!);
    }
  }

  final found = <Flashcard>[];
  final missing = <String>[];
  for (final entry in _entries(text)) {
    final key = _key(entry);
    final root = roots[key] ?? roots[_key(words[key] ?? '')];
    if (root == null) {
      if (!missing.contains(entry)) missing.add(entry);
    } else if (!found.contains(root)) {
      found.add(root);
    }
  }
  return (found: found, missing: missing);
}

/// The entries of a pasted list, as written.
Iterable<String> _entries(String text) sync* {
  for (final piece in text.split(RegExp(r'[\n,،;؛]'))) {
    final parts = piece.trim().split(RegExp(r'\s+'))
      ..removeWhere((part) => part.isEmpty);
    if (parts.isEmpty) continue;
    // ك ت ب is one root written out letter by letter.
    if (parts.length > 1 && parts.every((part) => _key(part).length == 1)) {
      yield parts.join(' ');
    } else {
      yield* parts;
    }
  }
}

/// An entry or a card's Arabic reduced to what identifies it: no spaces
/// or vowel marks, and every hamza spelling the same.
String _key(String arabic) =>
    normalizeArabic(arabic).replaceAll(' ', '').replaceAll(_hamzas, 'ء');

final RegExp _hamzas = RegExp('[اأإآؤئ]');
