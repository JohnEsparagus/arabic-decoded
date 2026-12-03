import 'package:arabic_decoded/models/flashcard.dart';
import 'package:arabic_decoded/models/sentence.dart';
import 'package:arabic_decoded/models/sentence_filter.dart';
import 'package:arabic_decoded/services/database_service.dart';
import 'package:arabic_decoded/utils/card_index.dart';
import 'package:arabic_decoded/utils/sentence_stats.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Flashcard _card(String arabic, CardKind kind, {String? root, int? rank}) {
  final card = Flashcard.newCard(
    arabicWord: arabic,
    englishTranslation: '',
    exampleSentence: '',
    deckId: 1,
    kind: kind,
    rootKey: root,
  );
  // The rank is the database's to set, so it comes in through a row.
  return Flashcard.fromMap({...card.toMap(), 'frequency_rank': rank});
}

SentenceRow _row(String arabic, SentenceStats stats) => (
  arabic: arabic,
  english: arabic,
  search: arabic,
  keys: const {},
  stats: stats,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a sentence\'s figures', () {
    final cards = [
      _card('ك ت ب', CardKind.root, rank: 26),
      _card('ق و ل', CardKind.root, rank: 900),
      _card('كَتَبَ', CardKind.word, root: 'ك ت ب'),
      _card('كِتَاب', CardKind.word, root: 'ك ت ب'),
      _card('قَالَ', CardKind.word, root: 'ق و ل'),
    ];
    final index = CardIndex(cards);
    final ranks = frequencyRanks(cards);

    test('words, roots and the rarest root are counted', () {
      final stats = sentenceStats('قال الكتاب كتب.', index, ranks);
      expect(stats.wordCount, 3);
      expect(stats.roots, {'ك ت ب', 'ق و ل'});
      expect(stats.unlinked, 0);
      expect(stats.rarestRank, 900);
    });

    test('a word the app doesn\'t teach counts as unknown, not as hard', () {
      final stats = sentenceStats('كتب الطالب.', index, ranks);
      expect(stats.wordCount, 2);
      expect(stats.roots, {'ك ت ب'});
      expect(stats.unlinked, 1);
      expect(stats.rarestRank, 26);
    });

    test('grammar words are left out', () {
      final stats = sentenceStats('هل كتب في الكتاب؟', index, ranks);
      expect(stats.wordCount, 4);
      expect(stats.unlinked, 0);
      expect(stats.roots, {'ك ت ب'});
    });

    test('a sentence with no root the app knows counts as hard', () {
      final stats = sentenceStats('ذهب الطالب.', index, ranks);
      expect(stats.roots, isEmpty);
      expect(stats.rarestRank, unranked);
    });
  });

  group('filtering the list', () {
    late DatabaseService db;
    late int qwl;

    // Short: one known root. Long: a known root and an unknown one.
    // Medium: an unknown root and a word the app doesn't teach.
    const short = 'جملة قصيرة';
    const long = 'جملة طويلة جدا';
    const medium = 'جملة متوسطة';

    setUp(() async {
      db = DatabaseService(pathOverride: inMemoryDatabasePath);
      final deck = await db.getOrCreateDeck('Roots');
      Future<int> root(String arabic, {required bool learnt}) =>
          db.insertFlashcard(
            _card(
              arabic,
              CardKind.root,
            ).copyWith(deckId: deck.id, isNew: !learnt),
          );
      await root('ك ت ب', learnt: true);
      qwl = await root('ق و ل', learnt: false);
      await db.replaceSentences(version: '1', [
        _row(short, (
          wordCount: 2,
          rarestRank: 26,
          unlinked: 0,
          roots: {'ك ت ب'},
        )),
        _row(long, (
          wordCount: 10,
          rarestRank: 900,
          unlinked: 0,
          roots: {'ك ت ب', 'ق و ل'},
        )),
        _row(medium, (
          wordCount: 6,
          rarestRank: unranked,
          unlinked: 1,
          roots: {'ق و ل'},
        )),
      ]);
    });

    Future<List<String>> shown(
      SentenceFilter filter, {
      String search = '',
    }) async {
      final page = await db.searchSentences(
        search: search,
        filter: filter,
        limit: 50,
      );
      // The count always agrees with what's listed.
      expect(
        await db.countSentences(search: search, filter: filter),
        page.length,
      );
      return page.map((s) => s.arabic).toList();
    }

    test('by length', () async {
      Future<List<String>> by(SentenceLength length) =>
          shown(SentenceFilter(length: length));
      expect(await by(SentenceLength.short), [short]);
      expect(await by(SentenceLength.medium), [medium]);
      expect(await by(SentenceLength.long), [long]);
      expect(await by(SentenceLength.any), [short, long, medium]);
    });

    test('by difficulty', () async {
      Future<List<String>> by(SentenceDifficulty difficulty) =>
          shown(SentenceFilter(difficulty: difficulty));
      expect(await by(SentenceDifficulty.easy), [short]);
      expect(await by(SentenceDifficulty.medium), [long]);
      expect(await by(SentenceDifficulty.hard), [medium]);
    });

    test('by how much is still unknown, following progress', () async {
      Future<List<String>> by(UnknownRoots unknown) =>
          shown(SentenceFilter(unknownRoots: unknown));
      expect(await by(UnknownRoots.none), [short]);
      expect(await by(UnknownRoots.half), [short, long]);

      // Learning ق و ل leaves only the untaught word in the medium one.
      await db.markMastered(qwl);
      expect(await by(UnknownRoots.none), [short, long]);
      expect(await by(UnknownRoots.half), [short, long, medium]);
    });

    test('by status, together with search and the others', () async {
      final id = (await db.searchSentences(search: long, limit: 1)).single.id;
      await db.setSentenceQueued(id, true);
      expect(await shown(const SentenceFilter(status: SentenceStatus.queued)), [
        long,
      ]);
      expect(
        await shown(const SentenceFilter(status: SentenceStatus.notAdded)),
        [short, medium],
      );
      expect(
        await shown(
          const SentenceFilter(
            length: SentenceLength.long,
            unknownRoots: UnknownRoots.half,
          ),
          search: 'طويلة',
        ),
        [long],
      );
      expect(
        await shown(
          const SentenceFilter(length: SentenceLength.short),
          search: 'طويلة',
        ),
        isEmpty,
      );
    });

    test('the badge counts what\'s set', () {
      expect(SentenceFilter.none.activeCount, 0);
      expect(
        const SentenceFilter(
          length: SentenceLength.short,
          status: SentenceStatus.queued,
        ).activeCount,
        2,
      );
    });
  });
}
