import 'package:arabic_decoded/models/flashcard.dart';
import 'package:arabic_decoded/utils/root_import.dart';
import 'package:flutter_test/flutter_test.dart';

Flashcard _root(String arabic) => Flashcard.newCard(
  arabicWord: arabic,
  englishTranslation: '',
  exampleSentence: '',
  deckId: 1,
  kind: CardKind.root,
);

Flashcard _word(String arabic, String root) => Flashcard.newCard(
  arabicWord: arabic,
  englishTranslation: '',
  exampleSentence: '',
  deckId: 1,
  kind: CardKind.word,
  rootKey: root,
);

void main() {
  final ktb = _root('ك ت ب');
  final qwl = _root('ق و ل');
  final amr = _root('أ م ر');
  final cards = [ktb, qwl, amr, _word('مَكْتَبَة', 'ك ت ب')];

  List<String> found(String text) =>
      matchRoots(text, cards).found.map((c) => c.arabicWord).toList();

  test('roots are found however they are written', () {
    expect(found('كتب'), ['ك ت ب']);
    expect(found('ك ت ب'), ['ك ت ب']);
    expect(found('كَتَبَ'), ['ك ت ب']);
    expect(found('ءمر'), ['أ م ر']);
    expect(found('امر'), ['أ م ر']);
  });

  test('a list splits on lines, commas and spaces between roots', () {
    expect(found('كتب\nقول'), ['ك ت ب', 'ق و ل']);
    expect(found('كتب، قول, أمر'), ['ك ت ب', 'ق و ل', 'أ م ر']);
    expect(found('كتب قول'), ['ك ت ب', 'ق و ل']);
    expect(found('ك ت ب\nق و ل'), ['ك ت ب', 'ق و ل']);
  });

  test('a word brings in its root', () {
    expect(found('مكتبة'), ['ك ت ب']);
  });

  test('each root comes once, in the order given', () {
    expect(found('قول\nكتب\nك ت ب\nمكتبة'), ['ق و ل', 'ك ت ب']);
  });

  test('what matches nothing is listed, once', () {
    final result = matchRoots('كتب\nزرف\nزرف\n', cards);
    expect(result.found, [ktb]);
    expect(result.missing, ['زرف']);
  });

  test('an empty list finds nothing', () {
    final result = matchRoots('  \n ,', cards);
    expect(result.found, isEmpty);
    expect(result.missing, isEmpty);
  });
}
