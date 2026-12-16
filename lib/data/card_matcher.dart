import 'card_catalog.dart';

/// Lowercases, drops accents and collapses whitespace, so `acuna` matches
/// `Acuña`.
String foldText(String text) {
  const accents = {
    'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n', //
  };
  return text
      .toLowerCase()
      .replaceAllMapped(RegExp('[áéíóúüñ]'), (m) => accents[m[0]]!)
      .replaceAll(RegExp(r'\s+'), ' ');
}

/// Orders [entries] by how well they fit [photoText], the text read from a
/// photo of either side of a card, and drops those with no real evidence.
///
/// A card needs its player's surname, or a card number distinctive enough to
/// stand alone. Year, set and variant only separate cards that pass that test:
/// fronts often omit them, and backs are full of unrelated years and numbers.
List<CatalogEntry> rankMatches(
  String photoText,
  Iterable<CatalogEntry> entries,
) {
  final words = _words(photoText);
  final scored = [
    for (final entry in entries)
      if (_score(words, entry) case final score?) (entry: entry, score: score),
  ]..sort((a, b) => b.score.compareTo(a.score));
  return [for (final match in scored) match.entry];
}

double? _score(Set<String> words, CatalogEntry entry) {
  final card = entry.card;
  final name = _words(card.player)
      .where((word) => !const {'jr', 'sr', 'ii', 'iii'}.contains(word))
      .toList();
  // Covers names printed without a gap, or read that way.
  final hasJoinedName = words.contains(name.join());
  final hasSurname = hasJoinedName || _hasWord(words, name.last);

  final number = _words(card.number).join();
  final hasNumber = number.length < 3
      ? words.contains(number)
      : words.map(_foldLookalikes).contains(_foldLookalikes(number));
  // `US175` can identify a card; `279` could be a career hit total.
  final isDistinctive =
      number.length >= 4 &&
      number.contains(RegExp('[a-z]')) &&
      number.contains(RegExp('[0-9]'));
  if (!hasSurname && !(hasNumber && isDistinctive)) return null;

  final nameShare = hasJoinedName
      ? 1.0
      : name.where((word) => _hasWord(words, word)).length / name.length;
  final setWords = _words(entry.set.name);
  final setShare = setWords.where(words.contains).length / setWords.length;
  final variant = card.variant;
  // Base cards beat variants unless the variant is actually named.
  final variantScore = variant == null
      ? 0.0
      : _words(variant).every(words.contains)
      ? 0.5
      : -0.5;
  return 5 * nameShare +
      (hasNumber ? (number.length < 3 ? 1 : 3) : 0) +
      (words.contains('${card.year}') ? 1 : 0) +
      setShare +
      variantScore;
}

Set<String> _words(String text) => {
  for (final word in foldText(text).split(' '))
    if (word.replaceAll(RegExp('[^a-z0-9]'), '') case final bare
        when bare.isNotEmpty)
      bare,
};

/// Whether [word] was read, allowing one wrong letter in longer words.
bool _hasWord(Set<String> words, String word) =>
    words.contains(word) ||
    (word.length >= 5 && words.any((other) => _differByOne(word, other)));

bool _differByOne(String a, String b) {
  if (a.length != b.length) return false;
  var differences = 0;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i] && ++differences > 1) return false;
  }
  return true;
}

/// Merges characters that text recognition confuses, such as `S` and `5`.
String _foldLookalikes(String text) => text
    .replaceAll('o', '0')
    .replaceAll(RegExp('[il]'), '1')
    .replaceAll('s', '5')
    .replaceAll('b', '8');
