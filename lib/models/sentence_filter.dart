/// What the sentence list is narrowed to, besides the search: any mix of
/// these, each `any` until chosen. Each option carries both its label and
/// the range it stands for, so the filter menu and the database query read
/// the same definition.
class SentenceFilter {
  const SentenceFilter({
    this.length = SentenceLength.any,
    this.difficulty = SentenceDifficulty.any,
    this.unknownRoots = UnknownRoots.any,
    this.status = SentenceStatus.any,
  });

  static const none = SentenceFilter();

  final SentenceLength length;
  final SentenceDifficulty difficulty;
  final UnknownRoots unknownRoots;
  final SentenceStatus status;

  /// How many of the filters are set, for the badge on the filter button.
  int get activeCount => [
    length != SentenceLength.any,
    difficulty != SentenceDifficulty.any,
    unknownRoots != UnknownRoots.any,
    status != SentenceStatus.any,
  ].where((set) => set).length;

  SentenceFilter copyWith({
    SentenceLength? length,
    SentenceDifficulty? difficulty,
    UnknownRoots? unknownRoots,
    SentenceStatus? status,
  }) => SentenceFilter(
    length: length ?? this.length,
    difficulty: difficulty ?? this.difficulty,
    unknownRoots: unknownRoots ?? this.unknownRoots,
    status: status ?? this.status,
  );

  @override
  bool operator ==(Object other) =>
      other is SentenceFilter &&
      other.length == length &&
      other.difficulty == difficulty &&
      other.unknownRoots == unknownRoots &&
      other.status == status;

  @override
  int get hashCode => Object.hash(length, difficulty, unknownRoots, status);
}

/// How many words a sentence has.
enum SentenceLength {
  any('Any'),
  short('Short', max: 4),
  medium('Medium', min: 5, max: 8),
  long('Long', min: 9);

  const SentenceLength(this.label, {this.min, this.max});

  final String label;
  final int? min;
  final int? max;

  /// What the option means, shown under it in the menu.
  String get description => switch (this) {
    any => '',
    short => 'Up to $max words',
    medium => '$min–$max words',
    long => '$min words or more',
  };
}

/// How hard a sentence is: how far down the frequency list its rarest
/// root is. A sentence with no root the app knows counts as hard.
enum SentenceDifficulty {
  any('Any'),
  easy('Easy', maxRank: 500),
  medium('Medium', minRank: 501, maxRank: 1500),
  hard('Hard', minRank: 1501);

  const SentenceDifficulty(this.label, {this.minRank, this.maxRank});

  final String label;
  final int? minRank;
  final int? maxRank;

  String get description => switch (this) {
    any => '',
    easy => 'Every root in the top $maxRank',
    medium => 'Rarest root ranked $minRank–$maxRank',
    hard => 'A root beyond the top ${SentenceDifficulty.medium.maxRank}',
  };
}

/// How much of a sentence is roots the user hasn't learnt yet, from their
/// own progress. A word the app doesn't teach counts as one unknown.
enum UnknownRoots {
  any('Any'),
  none('All known', maxPercent: 0),
  quarter('Up to 25% new', maxPercent: 25),
  half('Up to 50% new', maxPercent: 50);

  const UnknownRoots(this.label, {this.maxPercent});

  final String label;
  final int? maxPercent;
}

/// Where a sentence is in the user's studies.
enum SentenceStatus {
  any('Any'),
  notAdded('Not added'),
  queued('In my queue'),
  studying('Studying');

  const SentenceStatus(this.label);

  final String label;
}
