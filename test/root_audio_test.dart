import 'package:arabic_decoded/models/flashcard.dart';
import 'package:arabic_decoded/providers/settings_providers.dart';
import 'package:arabic_decoded/services/card_audio_player.dart';
import 'package:arabic_decoded/utils/root_audio.dart';
import 'package:arabic_decoded/utils/speech_audio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Flashcard _card(String arabic, CardKind kind) => Flashcard.newCard(
  arabicWord: arabic,
  englishTranslation: '',
  exampleSentence: '',
  deckId: 1,
  kind: kind,
);

void main() {
  // The same names tool/root_verbs.py gives the files it records.
  test('a root names its file one ASCII token per letter', () {
    expect(rootAudioSlug('ك ت ب'), 'k-t-b');
    expect(rootAudioSlug('ق و ل'), 'q-w-l');
    expect(rootAudioSlug('أ م ن'), 'hamza-m-n');
    expect(rootAudioSlug('ع ل م'), 'ain-l-m');
    expect(rootAudioSlug('ح ص ل'), 'hh-ss-l');
    expect(rootAudioSlug('ت ر ج م'), 't-r-j-m');
  });

  test('only a root has audio, and only once there is a host', () {
    const base = 'https://audio.example/';
    expect(
      rootAudioUrl(_card('ك ت ب', CardKind.root), base: base).toString(),
      'https://audio.example/roots/k-t-b.mp3',
    );
    expect(rootAudioUrl(_card('كَتَبَ', CardKind.word), base: base), isNull);
    expect(rootAudioUrl(_card('ك ت ب', CardKind.root), base: ''), isNull);
  });

  test(
    'playing roots on flip is on until switched off, and stays off',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      ProviderContainer open() => ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );

      final first = open();
      expect(first.read(playRootOnFlipProvider), isTrue);
      await first.read(playRootOnFlipProvider.notifier).set(false);
      first.dispose();

      final later = open();
      expect(later.read(playRootOnFlipProvider), isFalse);
      later.dispose();
    },
  );

  // The same names tool/generate_audio.py gives what it records.
  test('everything but a root is named by a hash of what it says', () {
    expect(speechFileName('كَتَبَ'), '1a31c3cbb834d28d');
    expect(speechFileName('بَاء'), '76c0ac485bc717a6');
    expect(speechFileName('كتب الطالب رسالة.'), '8122108a64b9996a');
    expect(
      speechAudioUrl(
        SpeechKind.sentence,
        'كتب الطالب رسالة.',
        base: 'https://audio.example/',
      ).toString(),
      'https://audio.example/sentences/8122108a64b9996a.mp3',
    );
  });

  test('each kind of card plays from its own folder', () {
    String? folderOf(Flashcard card) =>
        cardAudioUrl(card)?.pathSegments.reversed.skip(1).first;
    expect(folderOf(_card('ك ت ب', CardKind.root)), 'roots');
    expect(folderOf(_card('كَتَبَ', CardKind.word)), 'words');
    expect(folderOf(_card('فَاعِل', CardKind.pattern)), 'words');
    expect(folderOf(_card('ب', CardKind.letter)), 'letters');
    expect(
      folderOf(_card('كتب الطالب رسالة.', CardKind.sentence)),
      'sentences',
    );
    expect(cardAudioUrl(_card('Read once', CardKind.info)), isNull);
  });
}
