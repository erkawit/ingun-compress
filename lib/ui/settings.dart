import 'package:material_ui/material_ui.dart';

import '../files.dart';
import '../state.dart';
import '../text.dart';
import '../update.dart';
import 'parts.dart';
import 'update.dart';

class SettingsPage extends StatelessWidget {
  // Not const: a page that never changes would keep its old language and choices.
  // ignore: prefer_const_constructors_in_immutables
  SettingsPage({super.key});
  @override
  Widget build(BuildContext context) => Page2(
        title: t('settings'),
        sub: 'IngUn Compress $version',
        even: true,
        main: Panel(children: [
          Label(t('language')),
          Choice(value: app.thai, options: const {true: 'ไทย', false: 'English'}, onChanged: (v) => app.set(() => app.lang = v ? 'th' : 'en')),
          const SizedBox(height: 20),
          Label(t('theme')),
          Choice(
            value: app.theme,
            options: {ThemeMode.system: t('themeSystem'), ThemeMode.light: t('themeLight'), ThemeMode.dark: t('themeDark')},
            onChanged: (v) {
              app.set(() => app.theme = v);
              paintTitleBar(v.name);
            },
          ),
        ]),
        side: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (Updater.offered) UpdatePanel(),
          DefaultsPanel(),
          const SizedBox(height: 16),
          Panel(children: [
          Label(t('about')),
          Hint(t('offline'), icon: Icons.cloud_off_outlined),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => showLicensePage(
                  context: context, applicationName: 'IngUn Compress', applicationVersion: version, applicationIcon: Image.asset('assets/icon.png', height: 72)),
              child: Text(t('licenses')),
            ),
          ),
          ]),
        ]),
      );
}
