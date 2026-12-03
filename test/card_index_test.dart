import 'package:arabic_decoded/models/flashcard.dart';
import 'package:arabic_decoded/models/sentence.dart';
import 'package:arabic_decoded/utils/card_index.dart';
import 'package:flutter_test/flutter_test.dart';

Flashcard _card(
  int? id,
  String arabic,
  CardKind kind, {
  bool isNew = true,
  int interval = 0,
}) => Flashcard.newCard(
  arabicWord: arabic,
  englishTranslation: '',
  exampleSentence: '',
  deckId: 1,
  kind: kind,
).copyWith(id: id, isNew: isNew, interval: interval);

void main() {
  final kataba = _card(1, 'كَتَبَ', CardKind.word);
  final kitab = _card(2, 'كِتَاب', CardKind.word);
  final sentence = _card(3, 'كتب الطالب رسالة.', CardKind.sentence);
  final index = CardIndex([kataba, kitab, sentence]);

  test('a card is found again by its id', () {
    final stale = kataba.copyWith(interval: 99);
    expect(index.current(stale), same(kataba));
    final unknown = _card(42, 'x', CardKind.word);
    expect(index.current(unknown), same(unknown));
  });

  test('a word in a sentence is found however it is written', () {
    expect(index.wordIn('كتب'), same(kataba));
    expect(index.wordIn('الكتاب'), same(kitab));
    expect(index.wordIn('وكتابه'), same(kitab));
    expect(index.wordIn('رسالة'), isNull);
  });

  test('of two cards spelled the same, the better known is linked', () {
    final learnt = _card(4, 'كُتُب', CardKind.word, isNew: false, interval: 30);
    // كُتُب and كَتَبَ are both كتب without their vowels.
    expect(CardIndex([kataba, learnt]).wordIn('كتب'), same(learnt));
    expect(CardIndex([learnt, kataba]).wordIn('كتب'), same(learnt));
  });

  test('a sentence opens as its card, or as a stand-in until it has one', () {
    const queued = Sentence(
      id: 7,
      arabic: 'كتب الطالب رسالة.',
      english: 'The student wrote a letter.',
    );
    expect(index.forSentence(queued), same(sentence));

    const fresh = Sentence(id: 8, arabic: 'هذا كتاب.', english: 'A book.');
    final standIn = index.forSentence(fresh);
    expect(standIn.id, isNull);
    expect(standIn.kind, CardKind.sentence);
    expect(standIn.englishTranslation, 'A book.');
    // Once the stand-in is queued, it's found by its text.
    final saved = _card(9, 'هذا كتاب.', CardKind.sentence);
    expect(CardIndex([saved]).current(standIn), same(saved));
  });
}
