import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme_setting.dart';

/// What was searched for on this device, newest first. Kept only here, and for
/// whoever uses the device, signed in or not.
final recentSearchesProvider = NotifierProvider<RecentSearches, List<String>>(
  RecentSearches.new,
);

class RecentSearches extends Notifier<List<String>> {
  static const _key = 'recent_searches';

  /// The oldest are dropped beyond this.
  static const most = 10;

  @override
  List<String> build() =>
      ref.watch(preferencesProvider)?.getStringList(_key) ?? const [];

  /// Puts [query] first, once, however it was capitalized before.
  void add(String query) {
    if (query.isEmpty) return;
    _save([query, ..._without(query)].take(most).toList());
  }

  void remove(String query) => _save(_without(query));

  void clear() => _save(const []);

  List<String> _without(String query) => [
    for (final other in state)
      if (other.toLowerCase() != query.toLowerCase()) other,
  ];

  void _save(List<String> searches) {
    state = searches;
    ref.read(preferencesProvider)?.setStringList(_key, searches);
  }
}
