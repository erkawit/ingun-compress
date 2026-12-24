import 'package:desktop_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart';

import '../files.dart';
import '../text.dart';
import 'compress.dart';
import 'keys.dart';
import 'open.dart';
import 'pictures.dart';
import 'settings.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.files = const []});
  final List<String> files;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final compress = GlobalKey<CompressPageState>(), open = GlobalKey<OpenPageState>(), pictures = GlobalKey<PicturesPageState>();
  int tab = 0;
  bool over = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      take(widget.files);
      take(await openedFiles(take));
    });
  }

  void go(int i) => setState(() => tab = i);

  /// Files from outside go to the page that fits them.
  void take(List<String> files, {bool dropped = false}) {
    if (files.isEmpty || !mounted) return;
    final exts = files.map(extOf).toSet();
    if (exts.contains('ingunpub')) {
      go(3);
      addPersonFile(context, files.firstWhere((f) => extOf(f) == 'ingunpub'));
    } else if (files.length == 1 && (exts.single == 'ingun' || tab == 1 && dropped || !dropped && archiveExt.contains(exts.single))) {
      go(1);
      open.currentState!.load(files.single);
    } else if (dropped && tab == 2) {
      pictures.currentState!.add(files);
    } else {
      go(0);
      compress.currentState!.add(files);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = [
      (Icons.compress, t('compress')),
      (Icons.unarchive_outlined, t('open')),
      (Icons.photo_size_select_large, t('pictures')),
      (Icons.key_outlined, t('keys')),
      (Icons.settings_outlined, t('settings')),
    ];
    final pages = IndexedStack(index: tab, sizing: StackFit.expand, children: [
      CompressPage(key: compress, onKeys: () => go(3)),
      OpenPage(key: open, onKeys: () => go(3)),
      PicturesPage(key: pictures),
      const KeysPage(),
      const SettingsPage(),
    ]);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final body = wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            NavigationRail(
              selectedIndex: tab,
              onDestinationSelected: go,
              labelType: NavigationRailLabelType.all,
              minWidth: 96,
              leading: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Image.asset('assets/icon.png', height: 56, semanticLabel: 'IngUn Compress')),
              destinations: [
                for (final (icon, label) in items)
                  NavigationRailDestination(icon: Icon(icon), label: Text(label), padding: const EdgeInsets.symmetric(vertical: 5)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: pages),
          ])
        : pages;
    return Scaffold(
      body: SafeArea(
        child: DropTarget(
          enable: !phone,
          onDragEntered: (_) => setState(() => over = true),
          onDragExited: (_) => setState(() => over = false),
          onDragDone: (d) {
            setState(() => over = false);
            take([for (final f in d.files) f.path], dropped: true);
          },
          child: Stack(children: [
            body,
            if (over)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    margin: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: .10),
                      border: Border.all(color: cs.primary, width: 3),
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: go,
              destinations: [for (final (icon, label) in items) NavigationDestination(icon: Icon(icon), label: label)],
            ),
    );
  }
}
