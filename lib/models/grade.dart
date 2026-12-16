/// Companies that grade cards. Names match the prefixes in the database's
/// `grade_key` domain.
enum Grader { psa, bgs, sgc, cgc }

/// A card's condition: raw (ungraded), or a grader's score such as PSA 9.
class Grade {
  const Grade._(this.grader, this.score);

  static const raw = Grade._(null, null);

  /// Throws an [ArgumentError] unless [score] is 1 to 10 in half steps,
  /// excluding 9.5 for PSA, which does not award it.
  factory Grade.graded(Grader grader, double score) {
    final isHalfStep = score * 2 == (score * 2).roundToDouble();
    if (score < 1 ||
        score > 10 ||
        !isHalfStep ||
        (grader == Grader.psa && score == 9.5)) {
      throw ArgumentError.value(score, 'score', 'Not a valid grade');
    }
    return Grade._(grader, score);
  }

  /// Parses a [key] such as `raw`, `psa-10` or `bgs-9.5`.
  factory Grade.fromKey(String key) {
    if (key == 'raw') return raw;
    final match = _keyPattern.firstMatch(key);
    final grader = Grader.values.asNameMap()[match?.group(1)];
    if (match == null || grader == null) {
      throw FormatException('Not a valid grade key', key);
    }
    try {
      return Grade.graded(grader, double.parse(match.group(2)!));
    } on ArgumentError {
      throw FormatException('Not a valid grade key', key);
    }
  }

  static final _keyPattern = RegExp(r'^([a-z]+)-(10|[1-9](?:\.5)?)$');

  /// Null when raw.
  final Grader? grader;

  /// Null when raw.
  final double? score;

  bool get isRaw => grader == null;

  /// The form stored in the database.
  String get key => isRaw ? 'raw' : '${grader!.name}-$_scoreText';

  /// The form shown to users, such as `Raw` or `PSA 10`.
  String get label =>
      isRaw ? 'Raw' : '${grader!.name.toUpperCase()} $_scoreText';

  String get _scoreText =>
      score! % 1 == 0 ? score!.toInt().toString() : score!.toString();

  @override
  bool operator ==(Object other) =>
      other is Grade && other.grader == grader && other.score == score;

  @override
  int get hashCode => Object.hash(grader, score);

  @override
  String toString() => label;
}
