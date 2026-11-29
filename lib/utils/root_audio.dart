import '../config/audio_config.dart';
import '../models/flashcard.dart';

/// A root's audio file name, without the `.mp3`: one ASCII token per
/// letter, so ك ت ب is `k-t-b`. Must match SLUG in tool/root_verbs.py,
/// which named the files.
String rootAudioSlug(String root) =>
    root.split(' ').where((l) => l.isNotEmpty).map((l) => _slug[l]!).join('-');

/// Where [card]'s recorded verb is, or null if it isn't a root or there's
/// no audio host set yet. A root with no verb in the content has no file;
/// asking for it fails quietly.
Uri? rootAudioUrl(Flashcard card, {String base = rootAudioBaseUrl}) {
  if (base.isEmpty || card.kind != CardKind.root) return null;
  final letters = card.arabicWord.split(' ');
  if (letters.any((letter) => !_slug.containsKey(letter))) return null;
  return Uri.parse('$base${rootAudioSlug(card.arabicWord)}.mp3');
}

const _slug = {
  'ء': 'hamza', 'أ': 'hamza', 'ب': 'b', 'ت': 't', 'ث': 'th', 'ج': 'j', //
  'ح': 'hh', 'خ': 'kh', 'د': 'd', 'ذ': 'dh', 'ر': 'r', 'ز': 'z', //
  'س': 's', 'ش': 'sh', 'ص': 'ss', 'ض': 'dd', 'ط': 'tt', 'ظ': 'zz', //
  'ع': 'ain', 'غ': 'gh', 'ف': 'f', 'ق': 'q', 'ك': 'k', 'ل': 'l', //
  'م': 'm', 'ن': 'n', 'ه': 'h', 'و': 'w', 'ي': 'y', //
};
