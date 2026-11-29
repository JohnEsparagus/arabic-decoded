import 'package:arabic_decoded/models/flashcard.dart';
import 'package:arabic_decoded/providers/settings_providers.dart';
import 'package:arabic_decoded/utils/root_audio.dart';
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
      'https://audio.example/k-t-b.mp3',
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
}
