import 'card_catalog.dart';
import 'card_matcher.dart';

/// Searches tried per photo at most, since each can cost dozens of eBay calls.
const _maxQueries = 2;

/// Searches for the card [photoText] was read from, most specific first.
/// Empty if the text has neither a player's name nor a distinctive number.
///
/// Every word of a search must fit a card, so these keep to what is read
/// reliably: the player, year, brand and a card number such as `US175`.
List<String> photoQueries(String photoText) {
  final lines = [
    for (final line in photoText.split('\n'))
      if (line.trim() case final trimmed when trimmed.isNotEmpty) trimmed,
  ];
  final names = _names(lines);
  final brand = _brand(photoText);
  final year = _year(lines);
  final number = _number(lines);

  String join(List<String?> parts) => foldText(parts.nonNulls.join(' '));
  if (names.isEmpty) {
    if (number == null || (brand == null && year == null)) return const [];
    return [
      join([year, brand, number]),
    ];
  }
  return {
    for (final (index, name) in names.indexed) ...[
      join([name, year, brand, number]),
      // Backs can carry the year before the card's, and numbers are misread.
      if (index == 0) join([name, brand]),
    ],
  }.take(_maxQueries).toList();
}

/// What [searchFromPhoto] found, and the [query] that found it, or the first
/// tried if none did.
typedef PhotoSearch = ({String query, List<CatalogEntry> matches});

/// Searches [catalog] for the card in a photo, leaving out cards in [except].
/// Null if the text has nothing to search for.
Future<PhotoSearch?> searchFromPhoto(
  CardCatalog catalog,
  String photoText, {
  Set<String> except = const {},
}) async {
  final queries = photoQueries(photoText);
  if (queries.isEmpty) return null;
  for (final query in queries) {
    final found = rankMatches(photoText, (await catalog.search(query)).cards);
    final matches = [
      for (final entry in found)
        if (!except.contains(entry.card.id)) entry,
    ];
    if (matches.isNotEmpty) return (query: query, matches: matches);
  }
  return (query: queries.first, matches: const <CatalogEntry>[]);
}

/// Brands and sets as printed on cards. The first found wins, so names that
/// contain others, or share a card with them (Bowman is made by Topps), come
/// first.
const _brands = [
  'topps update',
  'topps chrome',
  'topps heritage',
  'topps traded',
  'stadium club',
  'gypsy queen',
  'bowman chrome',
  'bowman platinum',
  'bowman',
  'upper deck',
  'donruss optic',
  'donruss',
  'prizm',
  'mosaic',
  'contenders',
  'fleer',
  'topps',
  'panini',
  'score',
];

String? _brand(String photoText) {
  final text = ' ${_plain(photoText)} ';
  return _brands.where((brand) => text.contains(' $brand ')).firstOrNull;
}

/// The year on a copyright or brand line, or the only year there is. Other
/// years on a card's back are usually past seasons.
String? _year(List<String> lines) {
  final pattern = RegExp(r'(?<![0-9])(?:19|20)[0-9]{2}(?![0-9])');
  final latest = DateTime.now().year + 1;
  final all = <String>{};
  final marked = <String>[];
  for (final line in lines) {
    final years = [
      for (final match in pattern.allMatches(line))
        if (int.parse(match[0]!) <= latest) match[0]!,
    ];
    all.addAll(years);
    if (years.length == 1 &&
        (line.contains(RegExp('©|copyright', caseSensitive: false)) ||
            _brand(line) != null)) {
      marked.add(years.single);
    }
  }
  return marked.firstOrNull ?? (all.length == 1 ? all.single : null);
}

/// A card number with letters and digits, such as `US175`. Plain numbers are
/// left out: most on a card are statistics.
String? _number(List<String> lines) {
  final pattern = RegExp(
    r'(?<![A-Za-z0-9-])([A-Z]{1,4})-?([0-9]{1,4})(?![A-Za-z0-9])',
  );
  const notNumbers = {
    ...{'PSA', 'BGS', 'SGC', 'CGC', 'MT', 'NO', 'HR', 'AL', 'NL'},
    ...{'NFL', 'AFC', 'NFC', 'QB', 'RB', 'WR', 'TE', 'TD'},
  };
  for (final line in lines) {
    for (final match in pattern.allMatches(line)) {
      if (!notNumbers.contains(match[1])) return '${match[1]}${match[2]}';
    }
  }
  return null;
}

/// Words printed on cards that aren't part of a player's name.
final _notNames = {
  // Teams and their cities.
  ...'arizona diamondbacks atlanta braves baltimore orioles boston red sox '
          'chicago cubs white cincinnati reds cleveland guardians indians '
          'colorado rockies detroit tigers houston astros kansas city royals '
          'los angeles angels anaheim california dodgers miami florida marlins '
          'milwaukee brewers minnesota twins montreal expos new york mets '
          'yankees oakland athletics philadelphia phillies pittsburgh pirates '
          'san diego padres francisco giants seattle mariners st louis '
          'cardinals tampa bay devil rays texas rangers toronto blue jays '
          'washington nationals '
          // Football's. Not Dallas or Green, which are also players' names.
          'falcons ravens buffalo bills carolina panthers bears bengals browns '
          'cowboys denver broncos lions packers texans indianapolis colts '
          'jacksonville jaguars chiefs las vegas raiders chargers rams '
          'dolphins vikings england patriots orleans saints jets eagles '
          'steelers 49ers niners seahawks buccaneers tennessee titans '
          'commanders redskins'
      .split(' '),
  // Positions.
  ...'pitcher catcher first second third base baseman shortstop outfield '
          'outfielder infield infielder designated hitter left right center '
          'field fielder starting relief of ss dh lhp rhp inf lf rf cf '
          'quarterback running back wide receiver tight end linebacker '
          'cornerback safety tackle guard defensive offensive line lineman '
          'edge rusher kicker punter qb rb wr te lb cb db de dt ol dl'
      .split(' '),
  // Brands and card terms.
  ...'topps update chrome heritage traded bowman platinum upper deck donruss '
          'fleer panini score leaf stadium club gypsy queen series one two '
          'rookie rookies star stars card cards trading rc future prospect '
          'prospects debut all game edition collection inc company co '
          'prizm optic mosaic contenders phoenix prestige absolute certified '
          'rated downtown kaboom press proof '
          'gem mint near nm mt psa bgs sgc cgc beckett authentic'
      .split(' '),
  // Statistics and biography.
  ...'complete major minor league leagues american national mlb mlbpa '
          'baseball batting pitching record records totals total career season '
          'year club team bats throws height weight born home drafted draft '
          'acquired signed free agent highlights stats avg hr rbi era obp slg ops ab ip '
          'nfl nflpa football passing rushing receiving yards yds touchdown '
          'touchdowns td tds attempts att completions cmp interceptions int '
          'receptions rec tackles sacks games gp afc nfc super bowl pro '
          'college university heisman trophy '
          'so bb sb 2b 3b hits runs wins losses the and in by for with '
          'a an at to on is was his he'
      .split(' '),
};

const _suffixes = {'jr', 'sr', 'ii', 'iii'};

/// Likely player names without suffixes such as Jr., likeliest first.
List<String> _names(List<String> lines) {
  final cleaned = [for (final line in lines) _nameWords(line)];
  final found = <String>{
    for (final words in cleaned)
      if (words.length == 2 || words.length == 3) words.join(' '),
    // First and last names are often printed on separate lines. Lines with
    // digits are more likely statistics.
    for (var i = 0; i + 1 < cleaned.length; i++)
      if (cleaned[i].length == 1 &&
          cleaned[i + 1].length == 1 &&
          !'${lines[i]}${lines[i + 1]}'.contains(RegExp('[0-9]')))
        '${cleaned[i].single} ${cleaned[i + 1].single}',
  }.toList();

  // Backs repeat the player's surname in the write-up.
  final words = _plain(lines.join(' ')).split(' ');
  int mentions(String name) =>
      words.where((word) => word == name.split(' ').last).length;
  final order = {for (final (index, name) in found.indexed) name: index};
  return found..sort((a, b) {
    final byMentions = mentions(b).compareTo(mentions(a));
    return byMentions != 0 ? byMentions : order[a]!.compareTo(order[b]!);
  });
}

/// The words of [line] that could be a name, or none if it reads like a
/// sentence.
List<String> _nameWords(String line) {
  final words = line.split(RegExp(r'\s+'));
  final kept = <String>[];
  for (final word in words) {
    final bare = _plain(word).replaceAll(' ', '');
    if (bare.length < 2 || bare.contains(RegExp('[0-9]'))) continue;
    if (_notNames.contains(bare) || _suffixes.contains(bare)) continue;
    // Names start with a capital; most of a sentence doesn't.
    if (!word.contains(RegExp(r'^[^\p{L}]*\p{Lu}', unicode: true))) {
      return const [];
    }
    kept.add(_plain(word));
  }
  return kept;
}

/// Folded, with punctuation as spaces, as the card-search function reads
/// names: `O'Neill` is `o neill`.
String _plain(String text) =>
    foldText(text).replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
