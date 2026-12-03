import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/flashcard.dart';
import '../models/sentence.dart';
import '../models/sentence_filter.dart';
import '../utils/arabic_normalize.dart';
import 'database_providers.dart';
import 'study_session_provider.dart';

/// Up to twenty sentences containing a card's word: for a word card, that
/// word; for a root, any of the words built from it. Only asked for when
/// someone opens the "Sentences" section on a card, and dropped again
/// when they leave.
final sentencesForCardProvider = FutureProvider.autoDispose
    .family<List<Sentence>, int>((ref, cardId) async {
      await ref.watch(sentenceCorpusProvider.future);
      final cards = await ref.watch(allFlashcardsProvider.future);
      final card = cards.where((c) => c.id == cardId).firstOrNull;
      if (card == null) return const [];
      final words = switch (card.kind) {
        CardKind.word => [card],
        CardKind.root => cards.where(
          (c) =>
              c.kind == CardKind.word &&
              c.deckId == card.deckId &&
              c.rootKey == card.arabicWord,
        ),
        _ => const <Flashcard>[],
      };
      return ref.watch(databaseServiceProvider).getSentencesWithWords([
        for (final word in words) wordKey(word.arabicWord),
      ]);
    });

/// What the sentence explorer is showing: the search, the sentences
/// loaded so far, and whether there are more to fetch.
class SentenceExplorerState {
  final String query;
  final SentenceFilter filter;
  final List<Sentence> sentences;
  final bool hasMore;
  final bool loading;

  /// How many sentences match the search and filter.
  final int total;

  const SentenceExplorerState({
    this.query = '',
    this.filter = SentenceFilter.none,
    this.sentences = const [],
    this.hasMore = true,
    this.loading = false,
    this.total = 0,
  });

  SentenceExplorerState copyWith({
    List<Sentence>? sentences,
    bool? hasMore,
    bool? loading,
    int? total,
  }) => SentenceExplorerState(
    query: query,
    filter: filter,
    sentences: sentences ?? this.sentences,
    hasMore: hasMore ?? this.hasMore,
    loading: loading ?? this.loading,
    total: total ?? this.total,
  );
}

/// Pages through the corpus for the sentence explorer. Only what's been
/// scrolled to is ever in memory: a page is fetched when the list nears
/// its end, and a new search or filter starts again from the first page.
class SentenceExplorerNotifier extends Notifier<SentenceExplorerState> {
  static const pageSize = 40;

  /// Counts restarts, so a page that comes back after the search or filter
  /// has changed is recognised as stale and dropped.
  int _generation = 0;

  @override
  SentenceExplorerState build() {
    Future.microtask(() => _restart('', SentenceFilter.none));
    return const SentenceExplorerState(loading: true);
  }

  /// Starts over with a new search (empty for the whole corpus).
  Future<void> search(String query) => _restart(query, state.filter);

  /// Starts over with a new filter.
  Future<void> setFilter(SentenceFilter filter) =>
      _restart(state.query, filter);

  Future<void> _restart(String query, SentenceFilter filter) async {
    final generation = ++_generation;
    state = SentenceExplorerState(
      query: query,
      filter: filter,
      loading: true,
      total: state.total,
    );
    await ref.read(sentenceCorpusProvider.future);
    final db = ref.read(databaseServiceProvider);
    final search = normalizeArabic(query);
    final total = await db.countSentences(search: search, filter: filter);
    final page = await db.searchSentences(
      search: search,
      filter: filter,
      limit: pageSize,
    );
    if (generation != _generation) return;
    state = state.copyWith(
      sentences: page,
      hasMore: page.length == pageSize,
      loading: false,
      total: total,
    );
  }

  /// Fetches the next page, if there is one and none is on its way.
  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    final generation = _generation;
    final current = state;
    state = current.copyWith(loading: true);
    final page = await ref
        .read(databaseServiceProvider)
        .searchSentences(
          search: normalizeArabic(current.query),
          filter: current.filter,
          limit: pageSize,
          offset: current.sentences.length,
        );
    if (generation != _generation) return;
    state = current.copyWith(
      sentences: [...current.sentences, ...page],
      hasMore: page.length == pageSize,
      loading: false,
    );
  }

  /// Changes the sentence [arabic] wherever it's on show, if it is, so the
  /// list doesn't have to be fetched again.
  void update(String arabic, Sentence Function(Sentence) change) {
    state = state.copyWith(
      sentences: [
        for (final sentence in state.sentences)
          sentence.arabic == arabic ? change(sentence) : sentence,
      ],
    );
  }
}

final sentenceExplorerProvider =
    NotifierProvider<SentenceExplorerNotifier, SentenceExplorerState>(
      SentenceExplorerNotifier.new,
    );

/// Puts the sentence [arabic] in the study queue or takes it back out, and
/// brings everything showing it up to date. The one way a sentence is
/// queued, whether from a list of sentences or from its card. Returns its
/// card's id, or null if it no longer has one. Works offline like
/// everything else: it's a local write.
Future<int?> queueSentence(WidgetRef ref, String arabic, bool queued) async {
  final cardId = await ref
      .read(databaseServiceProvider)
      .setSentenceTextQueued(arabic, queued);
  ref
      .read(sentenceExplorerProvider.notifier)
      .update(arabic, (s) => s.copyWith(cardId: cardId, isQueued: queued));
  ref.invalidate(sentencesForCardProvider);
  ref.invalidate(allFlashcardsProvider);
  ref.invalidate(studySessionProvider);
  return cardId;
}

/// [queueSentence] for the add/remove button on a sentence: returns the
/// sentence as it now is.
Future<Sentence> toggleSentenceQueued(WidgetRef ref, Sentence sentence) async {
  final queued = !sentence.isQueued;
  final cardId = await queueSentence(ref, sentence.arabic, queued);
  return sentence.copyWith(cardId: cardId, isQueued: queued);
}
