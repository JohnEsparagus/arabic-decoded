import 'dart:math';

import '../models/flashcard.dart';
import 'arabic_normalize.dart';
import 'card_index.dart';
import 'sentence_tokens.dart';

/// What the sentence filters go by, worked out once per sentence when the
/// corpus is loaded (see `SentenceFilter`).
typedef SentenceStats = ({
  int wordCount,

  /// The frequency rank of its rarest root: [unranked] if it has none
  /// the app knows, or one isn't on the frequency list. Words the app
  /// doesn't teach don't count here (most sentences have some: a name, a
  /// conjugated verb): they count towards what's unknown instead.
  int rarestRank,

  /// Its words the app doesn't teach, each counted once. Grammar words
  /// (see [isGrammarWord]) aren't counted at all.
  int unlinked,

  /// The roots its words come from, each once.
  Set<String> roots,
});

/// Rarer than anything on the frequency list.
const unranked = 1 << 30;

/// Works out [SentenceStats] for [arabic], matching its words to cards the
/// same way its words link to them (see [CardIndex.wordIn]).
SentenceStats sentenceStats(
  String arabic,
  CardIndex index,
  Map<String, int> rootRanks,
) {
  final words = [
    for (final piece in splitSentence(arabic))
      if (piece.isWord) piece.text,
  ];
  final roots = <String>{};
  final unlinked = <String>{};
  for (final word in words.where((word) => !isGrammarWord(word))) {
    final root = index.wordIn(word)?.rootKey;
    root == null ? unlinked.add(wordKey(word)) : roots.add(root);
  }
  return (
    wordCount: words.length,
    rarestRank: roots.isEmpty
        ? unranked
        : roots.fold(
            0,
            (rarest, root) => max(rarest, rootRanks[root] ?? unranked),
          ),
    unlinked: unlinked.length,
    roots: roots,
  );
}

/// Every root card's place on the frequency list, by its Arabic.
Map<String, int> frequencyRanks(Iterable<Flashcard> cards) => {
  for (final card in cards)
    if (card.kind == CardKind.root && card.frequencyRank != null)
      card.arabicWord: card.frequencyRank!,
};
