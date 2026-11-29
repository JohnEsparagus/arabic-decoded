import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../models/flashcard.dart';
import '../utils/root_audio.dart';

/// Plays roots' recorded verbs (see [rootAudioUrl]). One player for the
/// app, so a new root cuts off the last one rather than talking over it.
///
/// A file that can't be had (offline, or a root with no recording) is
/// silence. There's no fallback to the device's own voice: most browsers
/// have no Arabic one and read it as gibberish.
class RootAudioPlayer {
  AudioPlayer? _player;

  Future<void> play(Flashcard card) async {
    final url = rootAudioUrl(card);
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

final rootAudioPlayerProvider = Provider<RootAudioPlayer>((ref) {
  final player = RootAudioPlayer();
  ref.onDispose(player.dispose);
  return player;
});
