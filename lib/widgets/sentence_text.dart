import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/card_index_provider.dart';
import '../screens/word_detail_screen.dart';
import '../theme/app_theme.dart';
import '../utils/mastery_level.dart';
import '../utils/sentence_tokens.dart';

/// An Arabic sentence whose words link to their cards: each word the app
/// teaches can be tapped to open that word's page (see [openCard]), and
/// the ones being studied are underlined in the colour of how well
/// they're known (the same colours as the stats chart). A word the app
/// teaches but hasn't been started gets a faint underline, so it's clear
/// it can be tapped.
///
/// The colour is an underline rather than the text colour so the sentence
/// stays as readable as any other, and so it isn't colour alone doing the
/// telling: an underlined word is one being learned.
class SentenceText extends ConsumerStatefulWidget {
  const SentenceText(
    this.sentence, {
    super.key,
    this.fontSize = 22,
    this.textAlign = TextAlign.start,
  });

  final String sentence;
  final double fontSize;
  final TextAlign textAlign;

  @override
  ConsumerState<SentenceText> createState() => _SentenceTextState();
}

class _SentenceTextState extends ConsumerState<SentenceText> {
  /// One per linked word, made fresh each build; the old ones are let go
  /// first, as a [TapGestureRecognizer] has to be.
  final _taps = <TapGestureRecognizer>[];

  void _releaseTaps() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _releaseTaps();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final index = ref.watch(cardIndexProvider);
    _releaseTaps();

    TextSpan word(String text) {
      final card = index.wordIn(text);
      if (card == null) return TextSpan(text: text);
      final level = masteryLevelOf(card);
      final started = level != MasteryLevel.unlearned;
      final tap = TapGestureRecognizer()..onTap = () => openCard(context, card);
      _taps.add(tap);
      return TextSpan(
        text: text,
        recognizer: tap,
        mouseCursor: SystemMouseCursors.click,
        style: TextStyle(
          decoration: TextDecoration.underline,
          decorationColor: started
              ? masteryChartColor(context, level)
              : colors.cardBorder,
          decorationThickness: started ? 2.5 : 1.5,
        ),
      );
    }

    return Text.rich(
      TextSpan(
        children: [
          for (final piece in splitSentence(widget.sentence))
            piece.isWord ? word(piece.text) : TextSpan(text: piece.text),
        ],
      ),
      style: arabicTextStyle(
        context,
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w400,
        color: colors.ink,
      ),
      textDirection: TextDirection.rtl,
      textAlign: widget.textAlign,
    );
  }
}

/// The key to [SentenceText]'s underlines: each level's colour and name.
class MasteryLegend extends StatelessWidget {
  const MasteryLegend({super.key});

  static const _levels = [
    MasteryLevel.weak,
    MasteryLevel.learning,
    MasteryLevel.strong,
    MasteryLevel.mastered,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final level in _levels)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 3,
                color: masteryChartColor(context, level),
              ),
              const SizedBox(width: 5),
              Text(
                masteryLabel(level),
                style: TextStyle(color: colors.inkMuted, fontSize: 12),
              ),
            ],
          ),
      ],
    );
  }
}
