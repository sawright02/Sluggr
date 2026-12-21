import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/theme_setting.dart';

/// The app's icon and name.
class Brand extends StatelessWidget {
  const Brand({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        Image.asset(
          'assets/icon/sluggr.png',
          width: 40,
          height: 40,
          excludeFromSemantics: true,
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Sluggr',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          ),
        ),
      ],
    );
  }
}

/// Switches between light, dark and the device's setting.
class AppearanceButton extends ConsumerWidget {
  const AppearanceButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setting = ref.watch(themeSettingProvider);
    return PopupMenuButton<ThemeMode>(
      tooltip: 'Appearance',
      icon: Icon(
        Theme.of(context).brightness == Brightness.dark
            ? Icons.dark_mode_outlined
            : Icons.light_mode_outlined,
      ),
      initialValue: setting,
      onSelected: ref.read(themeSettingProvider.notifier).choose,
      itemBuilder: (context) => [
        for (final (mode, label) in const [
          (ThemeMode.light, 'Light'),
          (ThemeMode.dark, 'Dark'),
          (ThemeMode.system, 'Same as device'),
        ])
          CheckedPopupMenuItem(
            value: mode,
            checked: mode == setting,
            child: Text(label),
          ),
      ],
    );
  }
}
