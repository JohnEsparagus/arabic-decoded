import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/campaign_sources.dart';
import '../models/deck.dart';
import '../models/flashcard.dart';
import '../providers/database_providers.dart';
import '../providers/settings_providers.dart';
import '../providers/study_session_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/root_preview_card.dart';
import '../widgets/tile_grid.dart';
import '../widgets/import_roots_dialog.dart';
import '../widgets/selection_bar.dart';
import 'alphabet_tab.dart';
import 'collections_tab.dart';
import 'frequency_view.dart';
import 'word_detail_screen.dart';
import 'words_tab.dart';

/// The "Campaigns" tab, in four parts: Alphabet (the 28 letters, for
/// anyone who can't read the script yet), Roots (every campaign, each a
/// themed group of roots the student works through in order), Words (the
/// words learnt so far, and the ones ready to be) and Collections (the
/// user's own lists of cards). It opens on Roots, the core of the app.
///
/// Holding a tile in the Roots or Words grid selects it, and more can be
/// tapped to join it; [SelectionBar] then offers the actions for all of
/// them at once.
class CampaignsBrowserScreen extends StatelessWidget {
  const CampaignsBrowserScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 4,
      initialIndex: 1,
      child: Column(
        children: [
          TabBar(
            labelPadding: EdgeInsets.symmetric(horizontal: 4),
            tabs: [
              Tab(text: 'Alphabet'),
              Tab(text: 'Roots'),
              Tab(text: 'Words'),
              Tab(text: 'Collections'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                AlphabetTab(),
                _RootsTab(),
                WordsTab(),
                CollectionsTab(),
              ],
            ),
          ),
          SelectionBar(),
        ],
      ),
    );
  }
}

/// Which way the Roots tab lists roots. Kept here rather than in the tab,
/// which is rebuilt from scratch when switching between tabs.
enum RootsView { campaigns, frequency }

class RootsViewNotifier extends Notifier<RootsView> {
  @override
  RootsView build() => RootsView.campaigns;

  void set(RootsView view) => state = view;
}

final rootsViewProvider = NotifierProvider<RootsViewNotifier, RootsView>(
  RootsViewNotifier.new,
);

/// The Roots tab: its two views, and the switch between them.
class _RootsTab extends ConsumerWidget {
  const _RootsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(rootsViewProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<RootsView>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: RootsView.campaigns,
                      label: Text('Campaigns'),
                    ),
                    ButtonSegment(
                      value: RootsView.frequency,
                      label: Text('Frequency'),
                    ),
                  ],
                  selected: {view},
                  onSelectionChanged: (selection) => ref
                      .read(rootsViewProvider.notifier)
                      .set(selection.single),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.playlist_add),
                tooltip: 'Import a list of roots',
                onPressed: () => showImportRoots(context),
              ),
            ],
          ),
        ),
        Expanded(
          child: view == RootsView.campaigns
              ? const _CampaignsView()
              : const FrequencyView(),
        ),
      ],
    );
  }
}

/// Every campaign as its own section, with a grid of its roots as compact
/// preview cards. Tapping a root opens the same [WordDetailScreen] the
/// Dictionary tab uses.
class _CampaignsView extends ConsumerWidget {
  const _CampaignsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final decksAsync = ref.watch(campaignDecksProvider);

    final colors = context.colors;
    return decksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Text(
          'Could not load campaigns:\n$error',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.inkMuted),
        ),
      ),
      data: (allDecks) {
        // The patterns and the alphabet have decks but aren't campaigns,
        // the Quran's deck is shown as the Quran list, on top, and the
        // frequency deck as the Frequency view.
        final decks = allDecks
            .where(
              (deck) =>
                  deck.name != patternsSource.deckName &&
                  deck.name != alphabetSource.deckName &&
                  deck.name != quranSource.deckName &&
                  deck.name != frequencySource.deckName,
            )
            .toList();
        if (decks.isEmpty) {
          return Center(
            child: Text(
              'No campaigns yet.',
              style: TextStyle(color: colors.inkMuted),
            ),
          );
        }
        final showResetButton = kDebugMode;
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: decks.length + 1 + (showResetButton ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 24),
          itemBuilder: (context, index) {
            if (index == 0) return const _QuranSection();
            if (index > decks.length) return const _ResetProgressButton();
            return _CampaignSection(deck: decks[index - 1]);
          },
        );
      },
    );
  }
}

/// The Quran campaign: the Quran's most common roots, most common first,
/// whichever campaign each one lives in. They're the same cards, so this
/// shows progress made anywhere. Always here to browse; the switch makes
/// these roots the first new cards. Folded to its first few rows until
/// opened, so it doesn't push the regular campaigns off the screen.
class _QuranSection extends ConsumerStatefulWidget {
  const _QuranSection();

  @override
  ConsumerState<_QuranSection> createState() => _QuranSectionState();
}

class _QuranSectionState extends ConsumerState<_QuranSection> {
  static const _folded = 12;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final roots =
        (ref.watch(allFlashcardsProvider).asData?.value ?? const <Flashcard>[])
            .where((card) => card.quranRank != null)
            .toList()
          ..sort((a, b) => a.quranRank!.compareTo(b.quranRank!));
    final learnt = roots.where((card) => !card.isNew).length;
    final shown = _expanded ? roots : roots.take(_folded).toList();

    return Card(
      color: Color.alphaBlend(
        colors.gold.withValues(alpha: 0.08),
        colors.cardSurface,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.menu_book_outlined, color: colors.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Quran',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Text(
                  '$learnt of ${roots.length} learnt',
                  style: TextStyle(color: colors.inkMuted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'The Quran\'s most common roots, most common first. Roots '
              'you learn in any campaign count here too.',
              style: TextStyle(color: colors.inkMuted),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Quran first'),
              subtitle: const Text('Learn these before anything else'),
              value: ref.watch(quranFirstProvider),
              onChanged: (value) =>
                  ref.read(quranFirstProvider.notifier).set(value),
            ),
            const SizedBox(height: 4),
            TileGrid(
              children: [
                for (final card in shown)
                  RootPreviewCard(
                    card: card,
                    onTap: () => openCard(context, card),
                  ),
              ],
            ),
            if (roots.length > _folded)
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(
                    _expanded ? 'Show fewer' : 'Show all ${roots.length}',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Debug-only escape hatch for wiping local data while testing — the daily
/// new-card cap, first-launch import, campaign progression, etc. are much
/// easier to re-test from a clean slate than by uninstalling the app.
/// `kDebugMode` strips this out of release builds automatically, so it
/// never reaches a real user.
class _ResetProgressButton extends ConsumerWidget {
  const _ResetProgressButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: TextButton.icon(
        onPressed: () => _confirmAndReset(context, ref),
        icon: const Icon(Icons.restart_alt, color: Colors.redAccent),
        label: const Text(
          'Reset all progress (debug)',
          style: TextStyle(color: Colors.redAccent),
        ),
      ),
    );
  }

  Future<void> _confirmAndReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset all progress?'),
        content: const Text(
          'Deletes every deck and flashcard and re-imports the campaigns '
          'from scratch. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(databaseServiceProvider).resetDatabase();
    ref.invalidate(campaignDecksProvider);
    ref.invalidate(deckFlashcardsProvider);
    ref.invalidate(dictionaryEntriesProvider);
    ref.invalidate(allFlashcardsProvider);
    ref.invalidate(reviewLogProvider);
    ref.invalidate(collectionsProvider);
    ref.invalidate(collectionFlashcardsProvider);
    ref.invalidate(studySessionProvider);
  }
}

class _CampaignSection extends ConsumerWidget {
  const _CampaignSection({required this.deck});

  final Deck deck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A campaign is its roots; its words are on the Words tab.
    final rootsAsync = ref
        .watch(deckFlashcardsProvider(deck.id!))
        .whenData(
          (cards) => cards.where((card) => card.kind == CardKind.root).toList(),
        );
    final colors = context.colors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    deck.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                rootsAsync.maybeWhen(
                  data: (roots) => Text(
                    '${roots.length} root${roots.length == 1 ? '' : 's'}',
                    style: TextStyle(color: colors.inkMuted),
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
            if (deck.description != null && deck.description!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(deck.description!, style: TextStyle(color: colors.inkMuted)),
            ],
            const SizedBox(height: 14),
            rootsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Text(
                'Could not load roots: $error',
                style: TextStyle(color: colors.inkMuted),
              ),
              data: (roots) {
                if (roots.isEmpty) {
                  return Text(
                    'No roots in this campaign yet.',
                    style: TextStyle(color: colors.inkMuted),
                  );
                }
                return TileGrid(
                  children: roots
                      .map(
                        (card) => RootPreviewCard(
                          card: card,
                          onTap: () => openCard(context, card),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
