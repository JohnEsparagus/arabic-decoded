import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/card_index.dart';
import 'database_providers.dart';

export '../utils/card_index.dart';

/// [CardIndex] over every card, rebuilt whenever the cards change.
final cardIndexProvider = Provider<CardIndex>(
  (ref) => CardIndex(ref.watch(allFlashcardsProvider).asData?.value ?? []),
);
