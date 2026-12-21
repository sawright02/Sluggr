import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// Settings kept on this device. Null means nothing is remembered, as in
/// tests.
final preferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// Whether the app is light, dark, or follows the device, which is the
/// default.
final themeSettingProvider = NotifierProvider<ThemeSetting, ThemeMode>(
  ThemeSetting.new,
);

class ThemeSetting extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.watch(preferencesProvider)?.getString(_key);
    return ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
  }

  void choose(ThemeMode mode) {
    state = mode;
    ref.read(preferencesProvider)?.setString(_key, mode.name);
  }
}
