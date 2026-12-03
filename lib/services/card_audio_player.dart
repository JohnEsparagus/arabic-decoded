import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../models/flashcard.dart';
import '../utils/root_audio.dart';
import '../utils/speech_audio.dart';
import '../utils/spoken_text.dart';

/// Where [card]'s own recording is: a root's verb, a word or pattern, a
/// letter's name, or a sentence. Null while there's no audio host.
Uri? cardAudioUrl(Flashcard card) {
  if (card.kind == CardKind.root) return rootAudioUrl(card);
  final kind = speechKindOf(card);
  return kind == null ? null : speechAudioUrl(kind, spokenText(card));
}

/// Plays the recordings on the audio host. One player for the app, so
/// something new cuts off whatever was playing rather than talking over
/// it.
///
/// A recording that can't be had (offline, or not recorded) is silence.
/// There's no fallback to the device's own voice: most browsers have no
/// Arabic one and read it as gibberish.
class CardAudioPlayer {
  AudioPlayer? _player;

  Future<void> play(Uri? url) async {
    if (url == null) return;
    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.setUrl(url.toString());
      await player.play();
    } catch (_) {
      // Missing file or no connection: say nothing.
    }
  }

  Future<void> dispose() async => _player?.dispose();
}

final cardAudioPlayerProvider = Provider<CardAudioPlayer>((ref) {
  final player = CardAudioPlayer();
  ref.onDispose(player.dispose);
  return player;
});
