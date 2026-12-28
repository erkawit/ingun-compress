import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import '../files.dart';
import '../state.dart';
import '../text.dart';
import 'browse.dart';
import 'compress.dart';
import 'keys.dart';
import 'open.dart';
import 'pictures.dart';
import 'settings.dart';
import 'update.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.files = const []});
  final List<String> files;
  @override
  State<HomePage> createState() => _HomePageState();
}

enum Tab { files, compress, open, pictures, keys, settings }

class _HomePageState extends State<HomePage> {
  final browse = GlobalKey<BrowsePageState>();
  final compress = GlobalKey<CompressPageState>(), open = GlobalKey<OpenPageState>(), pictures = GlobalKey<PicturesPageState>();

  /// iOS does not let an app look through the folders.
  final tabs = [for (final x in Tab.values) if (!Platform.isIOS || x != Tab.files) x];
  late Tab tab = tabs.first;
  bool over = false;

  @override
  void initState() {
    super.initState();
    // Text and choices come from the settings, which no widget announces.
    app.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // The Windows menu adds this to say that even an archive is to be compressed.
      final files = widget.files.where((f) => f != '--compress').toList();
      if (files.length < widget.files.length && files.isNotEmpty) {
        begin(files);
      } else {
        take(files);
      }
      take(await openedFiles(take));
    });
  }

  @override
  void dispose() {
    app.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  void go(Tab x) {
    // What other pages made shows up when coming back.
    if (x == Tab.files && tab != Tab.files) browse.currentState?.refresh();
    setState(() => tab = x);
  }

  void begin(List<String> files) {
    go(Tab.compress);
    compress.currentState!.begin(files);
  }

  void extract(String file) {
    go(Tab.open);
    open.currentState!.load(file);
  }

  /// Files from outside go to the page that fits them.
  void take(List<String> files, {bool dropped = false}) {
    if (files.isEmpty || !mounted) return;
    final exts = files.map(extOf).toSet();
    if (exts.contains('ingunpub')) {
      go(Tab.keys);
      addPersonFile(context, files.firstWhere((f) => extOf(f) == 'ingunpub'));
    } else if (files.length == 1 && (exts.single == 'ingun' || tab == Tab.open && dropped || !dropped && archiveExt.contains(exts.single))) {
      extract(files.single);
    } else if (dropped && tab == Tab.pictures) {
      pictures.currentState!.add(files);
    } else {
      go(Tab.compress);
      compress.currentState!.add(files);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = [
      for (final x in tabs)
        switch (x) {
          Tab.files => (Icons.folder_copy_outlined, t('files')),
          Tab.compress => (Icons.compress, t('compress')),
          Tab.open => (Icons.unarchive_outlined, t('open')),
          Tab.pictures => (Icons.photo_size_select_large, t('pictures')),
          Tab.keys => (Icons.key_outlined, t('keys')),
          Tab.settings => (Icons.settings_outlined, t('settings')),
        },
    ];
    final pages = IndexedStack(index: tabs.indexOf(tab), sizing: StackFit.expand, children: [
      for (final x in tabs)
        switch (x) {
          Tab.files => BrowsePage(
              key: browse,
              active: tab == Tab.files,
              onPick: () {
                go(Tab.compress);
                compress.currentState!.pick();
              },
              onCompress: begin,
              onExtract: extract,
              onShrink: (l) {
                go(Tab.pictures);
                pictures.currentState!.begin(l);
              }),
          Tab.compress => CompressPage(key: compress, onKeys: () => go(Tab.keys)),
          Tab.open => OpenPage(key: open, onKeys: () => go(Tab.keys)),
          Tab.pictures => PicturesPage(key: pictures),
          Tab.keys => KeysPage(),
          Tab.settings => SettingsPage(),
        },
    ]);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final body = wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            NavigationRail(
              selectedIndex: tabs.indexOf(tab),
              onDestinationSelected: (i) => go(tabs[i]),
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
            Column(children: [const UpdateBanner(), Expanded(child: body)]),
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
              selectedIndex: tabs.indexOf(tab),
              onDestinationSelected: (i) => go(tabs[i]),
              destinations: [for (final (icon, label) in items) NavigationDestination(icon: Icon(icon), label: label)],
            ),
    );
  }
}
