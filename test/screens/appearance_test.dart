import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sluggr/data/theme_setting.dart';
import 'package:sluggr/main.dart';

import '../fakes.dart';

void main() {
  testWidgets('switches to dark and light, and remembers it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    Future<void> start() async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(), // A fresh start, not an update.
          overrides: [
            ...fakeBackend(),
            preferencesProvider.overrideWithValue(preferences),
          ],
          child: const SluggrApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> choose(String label) async {
      await tester.tap(find.byTooltip('Appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    Brightness brightness() =>
        Theme.of(tester.element(find.text('Sluggr'))).brightness;

    await start();
    expect(brightness(), Brightness.light); // The test device's setting.
    await choose('Dark');
    expect(brightness(), Brightness.dark);

    await start();
    expect(brightness(), Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await choose('Light');
    expect(brightness(), Brightness.light);
    await choose('Same as device');
    expect(brightness(), Brightness.dark);
  });
}
