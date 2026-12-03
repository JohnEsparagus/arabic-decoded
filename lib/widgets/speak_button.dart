import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/online_provider.dart';
import '../services/card_audio_player.dart';
import '../theme/app_theme.dart';

/// A small speaker icon that plays a recording from the audio host (see
/// [cardAudioUrl] and speechAudioUrl). Takes up no space when there's no
/// recording to play or no connection to fetch it.
class SpeakButton extends ConsumerWidget {
  const SpeakButton({super.key, required this.url});

  final Uri? url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineProvider).asData?.value ?? false;
    if (url == null || !online) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.volume_up_outlined),
      color: context.colors.deepGreen,
      tooltip: 'Listen',
      visualDensity: VisualDensity.compact,
      onPressed: () => ref.read(cardAudioPlayerProvider).play(url),
    );
  }
}
