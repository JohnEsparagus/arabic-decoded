import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/flashcard.dart';
import '../providers/card_actions.dart';
import '../theme/app_theme.dart';
import '../widgets/card_actions_sheet.dart';
import '../widgets/flashcard_detail_content.dart';
import '../widgets/flashcard_frame.dart';

/// Opens [card]'s page. From another card's page it takes that page's
/// place rather than going on top of it, so following links from word to
/// root to word never piles up pages to go back through: back returns to
/// wherever the browsing started.
void openCard(BuildContext context, Flashcard card) {
  final navigator = Navigator.of(context);
  final route = MaterialPageRoute<void>(
    settings: const RouteSettings(name: WordDetailScreen.routeName),
    builder: (_) => WordDetailScreen(card: card),
  );
  final onCardPage =
      ModalRoute.of(context)?.settings.name == WordDetailScreen.routeName;
  onCardPage ? navigator.pushReplacement(route) : navigator.push(route);
}

/// A standalone page showing one flashcard's "back side" — reached by
/// tapping a word in the Dictionary tab or the Campaigns browser. Reuses
/// the exact same [FlashcardFrame] + [FlashcardDetailContent] the study
/// screen flips to, so a word looks the same everywhere it's shown. The
/// menu button opens the same actions that holding a card does, and a card
/// not started yet can be added to the queue from the button below it.
class WordDetailScreen extends StatelessWidget {
  const WordDetailScreen({super.key, required this.card});

  static const routeName = 'card';

  final Flashcard card;

  /// What the page is called: the meaning, for a root, word or pattern.
  /// A letter's "meaning" is a description of its sound and a sentence's
  /// is a whole sentence, neither of which fits a title bar.
  String get _title => switch (card.kind) {
    CardKind.letter => card.transliteration ?? card.arabicWord,
    CardKind.sentence => 'Sentence',
    CardKind.info => card.arabicWord,
    _ => card.englishTranslation,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [_OptionsButton(card: card)],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: FlashcardFrame(
                  accent: card.kind == CardKind.info
                      ? readOnceStyle(context, card).color
                      : null,
                  child: Center(child: FlashcardDetailContent(card: card)),
                ),
              ),
              if (card.kind != CardKind.info) _QueueButton(card: card),
            ],
          ),
        ),
      ),
    );
  }
}

/// The menu that holding a card brings up, from the title bar. Not there
/// for a sentence that isn't a card yet: it becomes one when it's added to
/// the queue, and the menu appears then.
class _OptionsButton extends ConsumerWidget {
  const _OptionsButton({required this.card});

  final Flashcard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = currentCopy(ref, card);
    if (current.id == null) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.more_vert),
      tooltip: 'Card options',
      onPressed: () => showCardActions(context, current),
    );
  }
}

/// Adds a card that hasn't been started to the queue, then says so and
/// offers to undo it. Nothing shows once a card has been started: it's
/// on the review schedule from then on.
class _QueueButton extends ConsumerWidget {
  const _QueueButton({required this.card});

  final Flashcard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = currentCopy(ref, card);
    if (!current.isNew) return const SizedBox.shrink();

    final colors = context.colors;
    final queued = current.queuedAt != null;
    void toggle() => CardActions(ref).setQueued(current, !queued);
    const padding = EdgeInsets.symmetric(vertical: 16);

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SizedBox(
        width: double.infinity,
        child: queued
            ? TextButton.icon(
                onPressed: toggle,
                style: TextButton.styleFrom(
                  padding: padding,
                  foregroundColor: colors.deepGreen,
                ),
                icon: const Icon(Icons.check),
                label: const Text('In your queue'),
              )
            : ElevatedButton.icon(
                onPressed: toggle,
                style: ElevatedButton.styleFrom(padding: padding),
                icon: const Icon(Icons.add),
                label: const Text('Add to queue'),
              ),
      ),
    );
  }
}
