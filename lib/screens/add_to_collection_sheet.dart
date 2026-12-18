import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../models/grade.dart';
import '../router.dart';
import 'card_tile.dart';

/// Adds the card to one of the user's collections, sending them to sign in
/// first if needed.
Future<void> addToCollection(
  BuildContext context,
  WidgetRef ref, {
  required String cardId,
  Grade? grade,
}) async {
  if (ref.read(currentUserProvider) == null) {
    context.push(signInPath(from: cardPath(cardId)));
    return;
  }
  final added = await showModalBottomSheet<({String id, String name})>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _AddToCollectionSheet(cardId: cardId, initialGrade: grade),
  );
  if (added == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('Added to ${added.name}.'),
      action: SnackBarAction(
        label: 'View',
        onPressed: () => context.push(collectionPath(added.id)),
      ),
    ),
  );
}

/// Every score [grader] awards, highest first.
List<double> scoresFor(Grader grader) => [
  for (var score = 10.0; score >= 1; score -= 0.5)
    if (!(grader == Grader.psa && score == 9.5)) score,
];

class _AddToCollectionSheet extends ConsumerStatefulWidget {
  const _AddToCollectionSheet({required this.cardId, this.initialGrade});

  final String cardId;
  final Grade? initialGrade;

  @override
  ConsumerState<_AddToCollectionSheet> createState() =>
      _AddToCollectionSheetState();
}

class _AddToCollectionSheetState extends ConsumerState<_AddToCollectionSheet> {
  static const _newCollection = '';

  final _newName = TextEditingController(text: 'My collection');

  /// A collection id, or [_newCollection]. Null until the user picks or the
  /// collections load.
  String? _collectionId;
  late Grader? _grader = widget.initialGrade?.grader;
  late double _score = widget.initialGrade?.score ?? 10;
  int _quantity = 1;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  Grade get _grade =>
      _grader == null ? Grade.raw : Grade.graded(_grader!, _score);

  Future<void> _save(String collectionId) async {
    final name = _newName.text.trim();
    if (collectionId == _newCollection && name.isEmpty) {
      setState(() => _error = 'Name the new collection.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final repository = ref.read(collectionRepositoryProvider);
    try {
      var target = (id: collectionId, name: name);
      if (collectionId == _newCollection) {
        final created = await repository.createCollection(name);
        target = (id: created.id, name: created.name);
      } else {
        final all = ref.read(collectionsProvider).value ?? const [];
        target = (
          id: collectionId,
          name: all
              .firstWhere((c) => c.collection.id == collectionId)
              .collection
              .name,
        );
      }
      await repository.addCard(
        collectionId: target.id,
        cardId: widget.cardId,
        grade: _grade,
        quantity: _quantity,
      );
      ref.invalidate(collectionsProvider);
      if (mounted) Navigator.pop(context, target);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Couldn’t save that. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final collections = ref.watch(collectionsProvider);
    final all = collections.value;
    if (all == null) {
      return SizedBox(
        height: 200,
        child: Center(
          child: collections.hasError
              ? const Text(
                  'Your collections aren’t loading right now. '
                  'Try again shortly.',
                )
              : const CircularProgressIndicator(),
        ),
      );
    }
    final collectionId =
        _collectionId ?? all.firstOrNull?.collection.id ?? _newCollection;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add to collection', style: text.titleLarge),
          const SizedBox(height: 16),
          if (all.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              initialValue: collectionId,
              decoration: const InputDecoration(
                labelText: 'Collection',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final contents in all)
                  DropdownMenuItem(
                    value: contents.collection.id,
                    child: Text(contents.collection.name),
                  ),
                const DropdownMenuItem(
                  value: _newCollection,
                  child: Text('New collection…'),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (id) => setState(() => _collectionId = id),
            ),
            const SizedBox(height: 16),
          ],
          if (collectionId == _newCollection) ...[
            TextField(
              controller: _newName,
              enabled: !_busy,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'New collection name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<Grader?>(
                  initialValue: _grader,
                  decoration: const InputDecoration(
                    labelText: 'Grade',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Raw')),
                    for (final grader in Grader.values)
                      DropdownMenuItem(
                        value: grader,
                        child: Text(grader.name.toUpperCase()),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (grader) => setState(() {
                          _grader = grader;
                          if (grader != null &&
                              !scoresFor(grader).contains(_score)) {
                            _score = 10;
                          }
                        }),
                ),
              ),
              if (_grader case final grader?) ...[
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<double>(
                    key: ValueKey(grader),
                    initialValue: _score,
                    decoration: const InputDecoration(
                      labelText: 'Score',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final score in scoresFor(grader))
                        DropdownMenuItem(
                          value: score,
                          child: Text(
                            Grade.graded(grader, score).label.split(' ').last,
                          ),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (score) => setState(() => _score = score!),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(child: Text('Quantity')),
              IconButton(
                tooltip: 'Fewer',
                icon: const Icon(Icons.remove),
                onPressed: _busy || _quantity == 1
                    ? null
                    : () => setState(() => _quantity--),
              ),
              Text('$_quantity', style: text.titleMedium),
              IconButton(
                tooltip: 'More',
                icon: const Icon(Icons.add),
                onPressed: _busy ? null : () => setState(() => _quantity++),
              ),
            ],
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 8),
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : () => _save(collectionId),
            child: Text('Add ${_grade.label}'),
          ),
        ],
      ),
    );
  }
}
