import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/sentence_filter.dart';
import '../providers/sentence_providers.dart';
import '../theme/app_theme.dart';

/// The filter button for the sentence list: opens [_SentenceFilterSheet],
/// and shows how many filters are on.
class SentenceFilterButton extends ConsumerWidget {
  const SentenceFilterButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(
      sentenceExplorerProvider.select((state) => state.filter.activeCount),
    );
    return IconButton(
      tooltip: 'Filter sentences',
      icon: Badge(
        isLabelVisible: active > 0,
        label: Text('$active'),
        child: const Icon(Icons.tune),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => const _SentenceFilterSheet(),
      ),
    );
  }
}

/// Every filter, each a row of choices. A choice applies at once, so the
/// list behind updates while the menu is open.
class _SentenceFilterSheet extends ConsumerWidget {
  const _SentenceFilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(
      sentenceExplorerProvider.select((state) => state.filter),
    );
    final total = ref.watch(
      sentenceExplorerProvider.select((state) => state.total),
    );
    void apply(SentenceFilter changed) =>
        ref.read(sentenceExplorerProvider.notifier).setFilter(changed);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Filter sentences',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            _Choices(
              title: 'Length',
              values: SentenceLength.values,
              selected: filter.length,
              label: (value) => value.label,
              hint: (value) => value.description,
              onSelected: (value) => apply(filter.copyWith(length: value)),
            ),
            _Choices(
              title: 'Difficulty',
              values: SentenceDifficulty.values,
              selected: filter.difficulty,
              label: (value) => value.label,
              hint: (value) => value.description,
              onSelected: (value) => apply(filter.copyWith(difficulty: value)),
            ),
            _Choices(
              title: 'Roots you don\'t know yet',
              values: UnknownRoots.values,
              selected: filter.unknownRoots,
              label: (value) => value.label,
              onSelected: (value) =>
                  apply(filter.copyWith(unknownRoots: value)),
            ),
            _Choices(
              title: 'Status',
              values: SentenceStatus.values,
              selected: filter.status,
              label: (value) => value.label,
              onSelected: (value) => apply(filter.copyWith(status: value)),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: filter.activeCount == 0
                      ? null
                      : () => apply(SentenceFilter.none),
                  child: const Text('Clear all'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Show $total'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One filter: its name, then a chip per choice, the chosen one ticked,
/// with what the chosen choice means underneath when it says more than
/// its name does.
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.title,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.hint,
  });

  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final String Function(T)? hint;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final note = hint?.call(selected) ?? '';
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: colors.inkMuted, fontSize: 13)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final value in values)
                ChoiceChip(
                  label: Text(label(value)),
                  selected: value == selected,
                  onSelected: (_) => onSelected(value),
                ),
            ],
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(note, style: TextStyle(color: colors.inkMuted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
