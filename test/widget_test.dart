import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:arabic_decoded/main.dart';
import 'package:arabic_decoded/providers/database_providers.dart';
import 'package:arabic_decoded/providers/settings_providers.dart';
import 'package:arabic_decoded/services/database_service.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await Future.delayed(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets(
    'Campaign tab studies cards, Dictionary browses + opens word detail, '
    'Campaigns tab browses the same deck as a root grid',
    (WidgetTester tester) async {
      // sqflite's internal locking uses real Timers, which the default
      // fake-async test zone can't resolve — pumping (and the real-time
      // waits between pumps) needs to happen inside `runAsync` so the
      // import -> read -> render chain can actually complete.
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseServiceProvider.overrideWithValue(
                DatabaseService(pathOverride: inMemoryDatabasePath),
              ),
              sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: const ArabicDecodedApp(),
          ),
        );
        // Startup is real work (the import), so wait for its result rather
        // than a fixed time that a busy machine can overrun.
        for (
          var i = 0;
          i < 75 && find.text('Welcome').evaluate().isEmpty;
          i++
        ) {
          await _settle(tester);
        }

        // Home tab is selected by default and opens on the welcome card:
        // nothing studied yet, so nothing to review and a day's worth of
        // new cards waiting.
        expect(find.text('Home'), findsWidgets); // app bar + nav label
        expect(find.text('Welcome'), findsOneWidget);
        expect(find.text('to review'), findsOneWidget);
        expect(find.text('Overall progress'), findsOneWidget);
        expect(find.text('Study today to start a streak'), findsOneWidget);
        expect(find.text('0 of 20 today'), findsOneWidget);
        expect(find.textContaining('Start with the alphabet'), findsOneWidget);

        // Starting drops into the flip-card study session, front-side-up.
        await tester.tap(find.text('Start studying'));
        await _settle(tester);
        expect(find.text('Show answer'), findsOneWidget);

        // The sidebar opens from the menu button and leads to the stats.
        // Nothing has been studied, so the headline numbers are all zero.
        await tester.tap(find.byTooltip('Open navigation menu'));
        await _settle(tester);
        for (final item in [
          'Account',
          'Lessons',
          'Stories',
          'Sentences',
          'Settings',
          'About',
          'Dev updates',
        ]) {
          expect(find.text(item), findsOneWidget);
        }
        await tester.tap(find.text('Learning stats'));
        await _settle(tester);
        expect(find.text('Day streak'), findsOneWidget);
        expect(find.text('Mastered'), findsNWidgets(2)); // tile + legend
        await tester.tap(find.text('Years'));
        await _settle(tester);
        expect(find.text('${DateTime.now().year}'), findsOneWidget);
        await tester.pageBack();
        await _settle(tester);

        // Lessons are all listed, locked until enough roots are learnt.
        await tester.tap(find.byTooltip('Open navigation menu'));
        await _settle(tester);
        await tester.tap(find.text('Lessons'));
        await _settle(tester);
        expect(find.text('Three letters, one idea'), findsOneWidget);
        expect(find.text('Opens after 3 more roots'), findsOneWidget);
        await tester.pageBack();
        await _settle(tester);

        // The sentence explorer lists the corpus a page at a time, and a
        // tap on + puts a sentence in the queue.
        await tester.tap(find.byTooltip('Open navigation menu'));
        await _settle(tester);
        await tester.tap(find.text('Sentences'));
        await _settle(tester);
        expect(find.textContaining(' sentences'), findsOneWidget);
        expect(find.text('The student wrote a letter.'), findsOneWidget);
        expect(find.byTooltip('In your queue. Tap to remove'), findsNothing);
        await tester.tap(find.byTooltip('Add to my queue').first);
        await _settle(tester);
        expect(find.byTooltip('In your queue. Tap to remove'), findsOneWidget);
        await tester.tap(find.byTooltip('In your queue. Tap to remove'));
        await _settle(tester);
        expect(find.byTooltip('In your queue. Tap to remove'), findsNothing);

        // A word in a sentence opens its card.
        await tester.tapOnText(find.textRange.ofSubstring('كتب').first);
        await _settle(tester);
        expect(find.text('kataba'), findsOneWidget);
        await tester.pageBack();
        await _settle(tester);

        // The sentence itself opens as a card, and can be queued from
        // there like any card; the list then shows it queued too.
        await tester.tap(find.text('The student wrote a letter.'));
        await _settle(tester);
        expect(find.text('Sentence'), findsOneWidget);
        expect(find.byTooltip('Card options'), findsNothing);
        await tester.tap(find.text('Add to queue'));
        await _settle(tester);
        expect(find.text('In your queue'), findsOneWidget);
        expect(find.byTooltip('Card options'), findsOneWidget);
        await tester.tap(find.text('In your queue'));
        await _settle(tester);
        expect(find.text('Add to queue'), findsOneWidget);
        await tester.pageBack();
        await _settle(tester);
        expect(find.byTooltip('In your queue. Tap to remove'), findsNothing);

        // The filter menu narrows the list as choices are made, and says
        // how many sentences are left.
        final everything = tester
            .widget<Text>(find.textContaining(' sentences'))
            .data;
        await tester.tap(find.byTooltip('Filter sentences'));
        await _settle(tester);
        await tester.tap(find.widgetWithText(ChoiceChip, 'Short'));
        await _settle(tester);
        expect(find.text('Up to 4 words'), findsOneWidget);
        await tester.tap(find.textContaining('Show '));
        await _settle(tester);
        expect(find.text('1'), findsOneWidget); // the badge
        expect(find.text(everything!), findsNothing);
        await tester.tap(find.byTooltip('Filter sentences'));
        await _settle(tester);
        await tester.tap(find.text('Clear all'));
        await _settle(tester);
        await tester.tap(find.textContaining('Show '));
        await _settle(tester);
        expect(find.text(everything), findsOneWidget);

        await tester.pageBack();
        await _settle(tester);

        // Switch to the Dictionary tab: it should already have the words
        // imported by the Campaign tab available to browse. Searching
        // brings "Taking" (أ خ ذ, from Absolute Core) to the top; the query
        // is cut short so it doesn't also match the search field's own
        // text.
        await tester.tap(find.text('Dictionary'));
        await _settle(tester);
        await tester.enterText(find.byType(TextField).first, 'Takin');
        await _settle(tester);
        expect(find.text('Taking'), findsOneWidget);

        // Holding a card brings up its actions. Starring it from there
        // shows up on the row straight away.
        // (Held by hand rather than with `longPress`: inside `runAsync`
        // the hold timer runs on the real clock, which pumping alone
        // doesn't move.)
        final hold = await tester.startGesture(
          tester.getCenter(find.text('Taking')),
        );
        await Future.delayed(const Duration(milliseconds: 700));
        await tester.pump();
        await hold.up();
        await _settle(tester);
        expect(find.text('Learn'), findsOneWidget);
        expect(find.text('Mark as mastered'), findsOneWidget);
        expect(find.text('Add to collection'), findsOneWidget);
        await tester.tap(find.text('Favorite'));
        await _settle(tester);
        expect(find.byIcon(Icons.star), findsOneWidget);

        // Tapping a word opens its detail view (the flashcard back side),
        // showing detail-only content that plain dictionary rows don't:
        // the transliteration and the mnemonic tip (its lightbulb marker is our
        // own widget chrome, not user-editable prose, so it's a stable
        // thing to assert on regardless of what the mnemonic text says).
        await tester.tap(find.text('Taking'));
        await _settle(tester);
        expect(find.text('ʾ-kh-dh'), findsOneWidget);
        expect(find.byIcon(Icons.lightbulb_outline), findsOneWidget);

        // The mnemonic can be replaced with one's own, and put back.
        await tester.tap(find.byTooltip('Edit mnemonic'));
        await _settle(tester);
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          'My own way to remember it',
        );
        await tester.tap(find.text('Save'));
        await _settle(tester);
        expect(find.text('My own way to remember it'), findsOneWidget);
        await tester.tap(find.byTooltip('Edit mnemonic'));
        await _settle(tester);
        await tester.tap(find.text('Use original'));
        await _settle(tester);
        expect(find.text('My own way to remember it'), findsNothing);

        // A card not started yet can be queued from here, and taken out
        // again. (The note from starring it would cover the button.)
        ScaffoldMessenger.of(
          tester.element(find.text('Add to queue')),
        ).removeCurrentSnackBar();
        await _settle(tester);
        await tester.tap(find.text('Add to queue'));
        await _settle(tester);
        expect(find.text('In your queue'), findsOneWidget);
        expect(find.text('Add to queue'), findsNothing);
        await tester.tap(find.text('In your queue'));
        await _settle(tester);
        expect(find.text('Add to queue'), findsOneWidget);

        // Roots and words are linked both ways: the root lists its
        // words, and a word has a link back to its root.
        expect(find.text('WORDS FROM THIS ROOT'), findsOneWidget);

        // Its sentences stay folded away until asked for, so the card
        // isn't cluttered; opening the section looks them up.
        expect(find.text('The student took the pen.'), findsNothing);
        await tester.ensureVisible(find.text('SENTENCES'));
        await tester.tap(find.text('SENTENCES'));
        await _settle(tester);
        expect(find.text('The student took the pen.'), findsOneWidget);
        await tester.tap(find.text('SENTENCES'));
        await _settle(tester);

        await tester.ensureVisible(find.text('to take'));
        await tester.tap(find.text('to take'));
        await _settle(tester);
        expect(find.text('The student took the pen.'), findsOneWidget);
        await tester.tap(find.text('FROM THE ROOT'));
        await _settle(tester);
        expect(find.text('WORDS FROM THIS ROOT'), findsOneWidget);
        // Following links swaps the page rather than stacking another, so
        // however far it went, one back is the dictionary again.
        await tester.pageBack();
        await _settle(tester);
        expect(find.text('WORDS FROM THIS ROOT'), findsNothing);
        expect(find.byType(BackButton), findsNothing);

        // Switch to the Campaigns tab: the Quran list on top, then the
        // campaigns, each a section with a grid of compact root cards.
        await tester.tap(find.text('Campaigns'));
        await _settle(tester);
        expect(find.text('Quran'), findsOneWidget);
        expect(find.text('0 of 105 learnt'), findsOneWidget);

        // Holding a root tile selects it, tapping another adds it, and
        // the bar acts on both: mastering two roots makes their words
        // ready to learn. (ق و ل and ك و ن, near the top of the Quran
        // list; each is also in Absolute Core further down, as the same
        // card, so the first match is the one on the list.)
        final holdTile = await tester.startGesture(
          tester.getCenter(find.text('q-w-l').first),
        );
        await Future.delayed(const Duration(milliseconds: 700));
        await tester.pump();
        await holdTile.up();
        await _settle(tester);
        expect(find.text('1 selected'), findsOneWidget);
        await tester.ensureVisible(find.text('k-w-n').first);
        await _settle(tester);
        await tester.tap(find.text('k-w-n').first);
        await _settle(tester);
        expect(find.text('2 selected'), findsOneWidget);
        await tester.tap(find.text('Mastered'));
        await _settle(tester);
        expect(find.text('2 selected'), findsNothing);
        expect(find.text('Marked 2 cards as mastered'), findsOneWidget);
        expect(find.text('2 of 105 learnt'), findsOneWidget);

        // The Frequency view lists the same cards, and filters them.
        await tester.tap(find.text('Frequency'));
        await _settle(tester);
        expect(find.text('2 of 2764 learnt'), findsOneWidget);
        expect(find.text('ḥ-k-m'), findsOneWidget);
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Mastered'));
        await _settle(tester);
        await tester.tap(find.widgetWithText(ChoiceChip, 'Mastered'));
        await _settle(tester);
        expect(find.text('q-w-l'), findsOneWidget);
        expect(find.text('k-w-n'), findsOneWidget);
        expect(find.text('k-t-b'), findsNothing);
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'All'));
        await _settle(tester);
        await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
        await _settle(tester);
        await tester.tap(
          find.descendant(
            of: find.byWidgetPredicate((widget) => widget is SegmentedButton),
            matching: find.text('Campaigns'),
          ),
        );
        await _settle(tester);

        // The regular campaigns are below it.
        await tester.dragUntilVisible(
          find.text('Absolute Core'),
          find.byType(ListView).first,
          const Offset(0, -300),
        );
        await _settle(tester);
        expect(find.text('Absolute Core'), findsOneWidget);

        // The Words part shows learnt words (none yet) and, as tiles, the
        // ones ready to be: the words of the two roots just mastered.
        // Collections always has Favorites.
        await tester.tap(find.text('Words'));
        await _settle(tester);
        expect(find.text('No words learnt yet.'), findsOneWidget);
        expect(find.text('Ready to learn'), findsOneWidget);
        expect(find.text('qāla'), findsOneWidget);
        // The Alphabet part has all 28 letters as tiles.
        await tester.tap(find.text('Alphabet'));
        await _settle(tester);
        expect(find.text('0 of 28 learnt'), findsOneWidget);
        expect(find.text('bāʾ'), findsOneWidget);
        await tester.tap(find.text('Collections'));
        await _settle(tester);
        expect(find.text('Favorites'), findsOneWidget);
        expect(find.text('New collection'), findsOneWidget);

        // A pasted list of roots goes into the queue, and can be kept as
        // a collection as well.
        await tester.tap(find.text('Roots'));
        await _settle(tester);
        await tester.tap(find.byTooltip('Import a list of roots'));
        await _settle(tester);
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          'كتب، ق و ل\nزرف',
        );
        await _settle(tester);
        expect(find.text('Found 2 roots'), findsOneWidget);
        expect(find.text('Not found: زرف'), findsOneWidget);
        await tester.tap(find.text('Save as a collection too'));
        await _settle(tester);
        expect(find.text('Add 2 to queue'), findsOneWidget);
        await tester.enterText(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextField),
              )
              .last,
          'Week 1',
        );
        await _settle(tester);
        await tester.tap(find.text('Add 2 to queue'));
        await _settle(tester);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('Added 2 roots to your queue'), findsOneWidget);
        await tester.tap(find.text('Collections'));
        await _settle(tester);
        expect(find.text('Week 1'), findsOneWidget);
      });
    },
  );
}
