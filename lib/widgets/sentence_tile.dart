import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/sentence.dart';
import '../providers/card_index_provider.dart';
import '../providers/sentence_providers.dart';
import '../screens/word_detail_screen.dart';
import '../theme/app_theme.dart';
import '../utils/speech_audio.dart';
import 'sentence_text.dart';
import 'speak_button.dart';

/// One sentence of the corpus: the Arabic with its words marked by how
/// well they're known (each opening its card), the English, and a button
/// that puts it in the study queue (or takes it back out). Tapping the
/// sentence opens it as a card.
///
/// [dense] drops the card around it, for use inside another card.
class SentenceTile extends ConsumerWidget {
  const SentenceTile({super.key, required this.sentence, this.dense = false});

  final Sentence sentence;
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final content = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SentenceText(sentence.arabic, fontSize: dense ? 19 : 22),
              const SizedBox(height: 2),
              Text(
                sentence.english,
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: dense ? 13 : 14,
                ),
              ),
            ],
          ),
        ),
        SpeakButton(url: speechAudioUrl(SpeechKind.sentence, sentence.arabic)),
        // Once it's being studied there's nothing left to add.
        if (sentence.isStudied)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Tooltip(
              message: 'In your reviews',
              child: Icon(Icons.check, color: colors.inkMuted),
            ),
          )
        else
          IconButton(
            icon: Icon(
              sentence.isQueued ? Icons.check_circle : Icons.add_circle_outline,
            ),
            color: colors.deepGreen,
            visualDensity: VisualDensity.compact,
            tooltip: sentence.isQueued
                ? 'In your queue. Tap to remove'
                : 'Add to my queue',
            onPressed: () => toggleSentenceQueued(ref, sentence),
          ),
      ],
    );
    // Tapping the sentence opens it as a card; its words and buttons
    // handle their own taps first.
    void open() =>
        openCard(context, ref.read(cardIndexProvider).forSentence(sentence));
    if (dense) {
      return InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: content,
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 6, 10),
          child: content,
        ),
      ),
    );
  }
}
