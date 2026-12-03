import '../models/flashcard.dart';
import '../models/sentence.dart';
import 'arabic_normalize.dart';
import 'mastery_level.dart';
import 'sentence_tokens.dart';

/// Lookups over every card, built once each time the cards change, so no
/// screen has to scan the whole list to find one: a card's latest copy, the
/// card a word in a sentence is, a sentence's card.
class CardIndex {
  CardIndex(Iterable<Flashcard> cards) {
    for (final card in cards) {
      if (card.id != null) _byId[card.id!] = card;
      switch (card.kind) {
        case CardKind.word:
          // The same spelling can be two cards (a verb and its noun, once
          // the vowels are gone): keep the better-known.
          final key = wordKey(card.arabicWord);
          final known = _wordsByKey[key];
          if (known == null ||
              masteryLevelOf(card).index > masteryLevelOf(known).index) {
            _wordsByKey[key] = card;
          }
        case CardKind.sentence:
          _sentencesByText[card.arabicWord] = card;
        default:
      }
    }
  }

  final _byId = <int, Flashcard>{};
  final _wordsByKey = <String, Flashcard>{};
  final _sentencesByText = <String, Flashcard>{};

  /// The latest copy of [card], since its progress, star or queue state may
  /// have changed since whichever list it came from was loaded. A sentence
  /// not yet in the queue has no id: it's found again by its text once it
  /// is.
  Flashcard current(Flashcard card) => switch (card) {
    Flashcard(:final id?) => _byId[id] ?? card,
    Flashcard(kind: CardKind.sentence) =>
      _sentencesByText[card.arabicWord] ?? card,
    _ => card,
  };

  /// The word card [word], as written in a sentence, is: tried in each
  /// form [wordKeys] gives, most likely first. Null for a word the app
  /// doesn't teach.
  Flashcard? wordIn(String word) {
    for (final key in wordKeys(word)) {
      final card = _wordsByKey[key];
      if (card != null) return card;
    }
    return null;
  }

  /// [sentence] as a card: its own, once it has one (see
  /// `queueSentence`), or until then one made up on the spot, with no id,
  /// so a sentence opens on the same page as any other card.
  Flashcard forSentence(Sentence sentence) =>
      _sentencesByText[sentence.arabic] ??
      Flashcard.newCard(
        arabicWord: sentence.arabic,
        englishTranslation: sentence.english,
        exampleSentence: '',
        deckId: 0,
        kind: CardKind.sentence,
      );
}
