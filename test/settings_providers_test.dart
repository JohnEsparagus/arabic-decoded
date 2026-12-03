import 'package:arabic_decoded/providers/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ProviderContainer> withSaved(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
  }

  final switches = {
    darkModeProvider: ('settings.dark_mode', false),
    studyWordsProvider: ('settings.study_words', false),
    studyAlphabetProvider: ('settings.study_alphabet', false),
    quranFirstProvider: ('settings.quran_first', false),
    playRootOnFlipProvider: ('play_root_on_flip', true),
  };

  test('each switch starts at its default', () async {
    final container = await withSaved({});
    for (final MapEntry(key: provider, value: (_, fallback))
        in switches.entries) {
      expect(container.read(provider), fallback);
    }
  });

  test('each switch reads what was saved under its key before', () async {
    final container = await withSaved({
      for (final (key, fallback) in switches.values) key: !fallback,
    });
    for (final MapEntry(key: provider, value: (_, fallback))
        in switches.entries) {
      expect(container.read(provider), !fallback);
    }
  });

  test('a change is saved under the same key', () async {
    final container = await withSaved({});
    await container.read(quranFirstProvider.notifier).set(true);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('settings.quran_first'), isTrue);
  });
}
