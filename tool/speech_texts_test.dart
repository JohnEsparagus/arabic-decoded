// Lists everything the app reads aloud, for tool/generate_audio.py to
// record. Run from the project root (it's a test only to get the app's
// content loaded the way the app loads it):
//
//     flutter test tool/speech_texts_test.dart
//
// Writes build/speech_texts.json: {folder: [text, ...]}. Each text is
// exactly what a speaker in the app asks for, so its file name (see
// speechFileName) is the one the app will look for.
import 'dart:convert';
import 'dart:io';

import 'package:arabic_decoded/repositories/local_flashcard_repository.dart';
import 'package:arabic_decoded/services/content_importer.dart';
import 'package:arabic_decoded/services/database_service.dart';
import 'package:arabic_decoded/utils/speech_audio.dart';
import 'package:arabic_decoded/utils/spoken_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('list every text the app speaks', () async {
    final db = DatabaseService(pathOverride: inMemoryDatabasePath);
    await ContentImporter(LocalFlashcardRepository(db)).importAll();
    final cards = await db.getAllFlashcards();

    final texts = {for (final kind in SpeechKind.values) kind: <String>{}};
    void add(SpeechKind kind, String text) {
      if (text.trim().isNotEmpty) texts[kind]!.add(text);
    }

    for (final card in cards) {
      final kind = speechKindOf(card);
      if (kind != null) add(kind, spokenText(card));
      if (card.exampleTranslation?.isNotEmpty ?? false) {
        add(SpeechKind.example, card.exampleSentence);
      }
    }
    final corpus = json.decode(
      File('assets/data/sentences.json').readAsStringSync(),
    ) as List;
    for (final sentence in corpus) {
      add(SpeechKind.sentence, sentence['arabic'] as String);
    }

    Directory('build').createSync(recursive: true);
    File('build/speech_texts.json').writeAsStringSync(
      const JsonEncoder.withIndent(' ').convert({
        for (final MapEntry(:key, :value) in texts.entries)
          key.folder: value.toList()..sort(),
      }),
    );
    for (final MapEntry(:key, :value) in texts.entries) {
      // ignore: avoid_print
      print('${key.folder}: ${value.length}');
    }
  });
}
