import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/flashcard.dart';
import '../providers/tts_providers.dart';
import '../services/root_audio_player.dart';
import '../theme/app_theme.dart';
import '../utils/root_audio.dart';

/// A small speaker icon that reads [text] aloud. Takes up no space at all
/// when reading aloud isn't available (see [canSpeakProvider]).
class SpeakButton extends ConsumerWidget {
  const SpeakButton({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(canSpeakProvider)) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.volume_up_outlined),
      color: context.colors.deepGreen,
      tooltip: 'Listen',
      visualDensity: VisualDensity.compact,
      onPressed: () => ref.read(ttsServiceProvider).speak(text),
    );
  }
}

/// The speaker for a root: plays its recorded verb (كَتَبَ for ك ت ب)
/// rather than reading anything aloud. Only there once the audio is
/// hosted (see [rootAudioUrl]) and while there's a connection to fetch it.
class RootAudioButton extends ConsumerWidget {
  const RootAudioButton({super.key, required this.card});

  final Flashcard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineProvider).asData?.value ?? false;
    if (rootAudioUrl(card) == null || !online) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.volume_up_outlined),
      color: context.colors.deepGreen,
      tooltip: 'Listen',
      visualDensity: VisualDensity.compact,
      onPressed: () => ref.read(rootAudioPlayerProvider).play(card),
    );
  }
}
