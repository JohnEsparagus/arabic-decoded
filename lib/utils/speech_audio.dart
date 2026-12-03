import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../config/audio_config.dart';
import '../models/flashcard.dart';

/// The recorded audio's folders on the audio host, one per kind of thing
/// read aloud. Roots are named by [rootAudioSlug] (see root_audio.dart);
/// everything else by [speechFileName].
enum SpeechKind {
  word('words'),
  letter('letters'),
  example('examples'),
  sentence('sentences');

  const SpeechKind(this.folder);

  final String folder;
}

/// Which folder a card's own speaker plays from, or null for a root (it
/// has its own) or a card with nothing to say.
SpeechKind? speechKindOf(Flashcard card) => switch (card.kind) {
  CardKind.word || CardKind.pattern => SpeechKind.word,
  CardKind.letter => SpeechKind.letter,
  CardKind.sentence => SpeechKind.sentence,
  CardKind.root || CardKind.info => null,
};

/// A recording's file name, without the `.mp3`: the start of the SHA-1 of
/// exactly the text it says. Same text, same file, wherever it appears.
/// Must match file_name in tool/generate_audio.py.
String speechFileName(String text) =>
    sha1.convert(utf8.encode(text.trim())).toString().substring(0, 16);

/// Where the recording of [text] is, or null while there's no audio host.
Uri? speechAudioUrl(
  SpeechKind kind,
  String text, {
  String base = rootAudioBaseUrl,
}) {
  if (base.isEmpty || text.trim().isEmpty) return null;
  return Uri.parse('$base${kind.folder}/${speechFileName(text)}.mp3');
}
