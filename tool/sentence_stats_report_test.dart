// How the sentence filters split the real corpus, to check the cut-offs
// make sense. Run from the project root:
// ignore_for_file: avoid_print
//
//     flutter test tool/sentence_stats_report_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:arabic_decoded/models/sentence_filter.dart';
import 'package:arabic_decoded/repositories/local_flashcard_repository.dart';
import 'package:arabic_decoded/services/content_importer.dart';
import 'package:arabic_decoded/services/database_service.dart';
import 'package:arabic_decoded/utils/card_index.dart';
import 'package:arabic_decoded/utils/sentence_stats.dart';
import 'package:arabic_decoded/utils/sentence_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('report', () async {
    final db = DatabaseService(pathOverride: inMemoryDatabasePath);
    await ContentImporter(LocalFlashcardRepository(db)).importAll();
    await ContentImporter(LocalFlashcardRepository(db)).importSentences();
    for (final filter in const [
      SentenceFilter.none,
      SentenceFilter(difficulty: SentenceDifficulty.easy),
      SentenceFilter(unknownRoots: UnknownRoots.half),
      SentenceFilter(
        unknownRoots: UnknownRoots.quarter,
        length: SentenceLength.short,
      ),
    ]) {
      final watch = Stopwatch()..start();
      final count = await db.countSentences(filter: filter);
      final page = await db.searchSentences(filter: filter, limit: 40);
      print('query ${filter.activeCount} filters: $count sentences, '
          'first page of ${page.length} in ${watch.elapsedMilliseconds} ms');
    }
    final cards = await db.getAllFlashcards();
    final index = CardIndex(cards);
    final ranks = frequencyRanks(cards);
    final corpus =
        (json.decode(File('assets/data/sentences.json').readAsStringSync())
                as List)
            .map((e) => e['arabic'] as String)
            .toList();

    final stats = [for (final s in corpus) sentenceStats(s, index, ranks)];
    String share(int n) => '$n (${(100 * n / stats.length).round()}%)';
    for (final length in SentenceLength.values.skip(1)) {
      final n = stats
          .where(
            (s) =>
                s.wordCount >= (length.min ?? 0) &&
                s.wordCount <= (length.max ?? 1 << 30),
          )
          .length;
      print('length ${length.label}: ${share(n)}');
    }
    for (final difficulty in SentenceDifficulty.values.skip(1)) {
      final n = stats
          .where(
            (s) =>
                s.rarestRank >= (difficulty.minRank ?? 0) &&
                s.rarestRank <= (difficulty.maxRank ?? 1 << 30),
          )
          .length;
      print('difficulty ${difficulty.label}: ${share(n)}');
    }
    print(
      'with a word the app doesn\'t teach: '
      '${share(stats.where((s) => s.unlinked > 0).length)}',
    );
    final untaught = <String, int>{};
    for (final s in corpus) {
      for (final p in splitSentence(s)) {
        if (p.isWord &&
            !isGrammarWord(p.text) &&
            index.wordIn(p.text)?.rootKey == null) {
          untaught.update(p.text, (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
    final top = untaught.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    print(
      'most common untaught words: '
      '${top.take(25).map((e) => '${e.key} ${e.value}').join(', ')}',
    );
  });
}
