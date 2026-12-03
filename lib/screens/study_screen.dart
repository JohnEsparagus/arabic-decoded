import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/flashcard.dart';
import '../providers/settings_providers.dart';
import '../providers/study_session_provider.dart';
import '../providers/online_provider.dart';
import '../services/card_audio_player.dart';
import '../services/scheduler.dart';
import '../theme/app_theme.dart';
import '../widgets/card_actions_sheet.dart';
import '../widgets/flashcard_detail_content.dart';
import '../widgets/flashcard_frame.dart';

/// The flip-card + SM-2 grading UI for the global study session: due
/// reviews first, then new cards (capped per day, pulled in campaign
/// order). Body content only (no Scaffold/AppBar) so it can be embedded
/// directly in the Campaign tab.
class StudySessionView extends ConsumerWidget {
  const StudySessionView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(studySessionProvider);
    final notifier = ref.read(studySessionProvider.notifier);

    if (session.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final card = session.current;
    if (card == null) {
      return _SessionComplete(reviewedCount: session.reviewedCount);
    }

    // A read-once card has nothing to recall, so nothing to flip or
    // grade: it's shown whole, with one way forward.
    if (card.kind == CardKind.info) {
      return _Keys(
        onFlip: notifier.dismiss,
        child: Column(
          children: [
            Expanded(
              child: FlashcardFrame(
                accent: readOnceStyle(context, card).color,
                child: Center(child: FlashcardDetailContent(card: card)),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: notifier.dismiss,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      );
    }

    return _Keys(
      onFlip: session.revealed ? null : notifier.flip,
      onGrade: session.revealed ? notifier.grade : null,
      child: Column(
        children: [
          _PhaseLabel(phase: session.phase),
          const SizedBox(height: 4),
          Text(
            '${session.reviewedCount} seen',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: context.colors.inkMuted),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: GestureDetector(
              onTap: notifier.flip,
              onLongPress: () => showCardActions(context, card),
              child: FlipCard(card: card, revealed: session.revealed),
            ),
          ),
          const SizedBox(height: 16),
          if (!session.revealed)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: notifier.flip,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Show answer'),
              ),
            )
          else
            _GradeButtons(card: card, onGrade: notifier.grade),
        ],
      ),
    );
  }
}

/// Keyboard study, for the web app: Enter or Space turns the card,
/// then 1–4 grades it, Again to Easy.
class _Keys extends StatelessWidget {
  const _Keys({required this.child, this.onFlip, this.onGrade});

  final Widget child;
  final VoidCallback? onFlip;
  final void Function(Grade grade)? onGrade;

  @override
  Widget build(BuildContext context) {
    final flip = onFlip, grade = onGrade;
    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ];
    return CallbackShortcuts(
      bindings: {
        if (flip != null) ...{
          const SingleActivator(LogicalKeyboardKey.enter): flip,
          const SingleActivator(LogicalKeyboardKey.numpadEnter): flip,
          const SingleActivator(LogicalKeyboardKey.space): flip,
        },
        if (grade != null)
          for (final g in Grade.values)
            SingleActivator(digits[g.rating - 1]): () => grade(g),
      },
      child: Focus(autofocus: true, child: child),
    );
  }
}

class _PhaseLabel extends StatelessWidget {
  const _PhaseLabel({required this.phase});

  final StudyPhase phase;

  @override
  Widget build(BuildContext context) {
    final isReview = phase == StudyPhase.review;
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isReview
            ? colors.deepGreen.withValues(alpha: 0.12)
            : colors.gold.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isReview ? 'Review' : 'New card',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isReview ? colors.deepGreen : const Color(0xFF8A6A1D),
        ),
      ),
    );
  }
}

/// A card that turns over to show its back: the Arabic alone on the front,
/// [FlashcardDetailContent] on the back. Also used by [PracticeScreen].
///
/// Turning a card face up plays its recording (a root's verb, a word, a
/// letter's name, a sentence), as the speaker on its back does, unless
/// that's switched off in Settings.
class FlipCard extends ConsumerStatefulWidget {
  const FlipCard({super.key, required this.card, required this.revealed});

  final Flashcard card;
  final bool revealed;

  @override
  ConsumerState<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends ConsumerState<FlipCard> {
  @override
  void didUpdateWidget(FlipCard old) {
    super.didUpdateWidget(old);
    final turnedUp =
        widget.revealed && !old.revealed && widget.card.id == old.card.id;
    // Offline there's nothing to fetch, so it just doesn't play.
    final online = ref.read(onlineProvider).asData?.value ?? false;
    if (turnedUp && online && ref.read(playRootOnFlipProvider)) {
      ref.read(cardAudioPlayerProvider).play(cardAudioUrl(widget.card));
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final revealed = widget.revealed;
    return TweenAnimationBuilder<double>(
      key: ValueKey(card.id),
      tween: Tween(begin: 0, end: revealed ? 1 : 0),
      duration: const Duration(milliseconds: 300),
      builder: (context, value, child) {
        final angle = value * pi;
        final showBack = value > 0.5;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(angle),
          child: showBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(pi),
                  child: FlashcardFrame(
                    child: Center(child: FlashcardDetailContent(card: card)),
                  ),
                )
              : FlashcardFrame(child: _CardFront(card: card)),
        );
      },
    );
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({required this.card});

  final Flashcard card;

  @override
  Widget build(BuildContext context) {
    // A word and a pattern can be spelled the same (فَاعِل is both), so
    // the front says which kind of card is being asked about.
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          card.kind.name.toUpperCase(),
          style: TextStyle(
            color: context.colors.inkMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          card.arabicWord,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          style: arabicTextStyle(
            context,
            // A whole sentence needs room that a single word doesn't.
            fontSize: card.kind == CardKind.sentence ? 30 : 56,
            color: context.colors.ink,
          ),
        ),
      ],
    );
  }
}

/// The four grades, each with when the card would come back if picked,
/// worked out by the same scheduler that grading uses.
class _GradeButtons extends StatelessWidget {
  const _GradeButtons({required this.card, required this.onGrade});

  final Flashcard card;
  final void Function(Grade grade) onGrade;

  @override
  Widget build(BuildContext context) {
    // "Again" puts the card back in this session's queue, so it's next
    // seen today whatever the schedule says after that.
    String when(Grade grade) => grade == Grade.again
        ? 'today'
        : formatInterval(scheduleFor(card, grade).interval);
    final buttons = [
      (Grade.again, 'Again', const Color(0xFFB3432D)),
      (Grade.hard, 'Hard', const Color(0xFFBE8A3A)),
      (Grade.good, 'Good', context.colors.deepGreen),
      (Grade.easy, 'Easy', const Color(0xFF2E6E8E)),
    ];
    return Row(
      children: [
        for (final (index, (grade, label, color)) in buttons.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: _GradeButton(
              label: label,
              when: when(grade),
              color: color,
              onPressed: () => onGrade(grade),
            ),
          ),
        ],
      ],
    );
  }
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.label,
    required this.when,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final String when;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          Text(
            when,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }
}

class _SessionComplete extends StatelessWidget {
  const _SessionComplete({required this.reviewedCount});

  final int reviewedCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, color: colors.deepGreen, size: 64),
          const SizedBox(height: 16),
          Text(
            reviewedCount == 0
                ? 'Nothing to study right now.'
                : 'All done! Reviewed $reviewedCount card${reviewedCount == 1 ? '' : 's'}.',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(color: colors.ink),
            textAlign: TextAlign.center,
          ),
          if (reviewedCount == 0) ...[
            const SizedBox(height: 8),
            Text(
              'Come back tomorrow for more new cards, or check the '
              'Campaigns tab to see what\'s ahead.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}
