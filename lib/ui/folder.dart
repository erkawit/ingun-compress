import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core.dart';
import '../files.dart';
import '../text.dart';
import 'browse.dart';
import 'parts.dart';
import 'table.dart';

/// Lets the person choose a folder on an Android phone. The system's own way
/// refuses Downloads and the top of the storage, so it only serves where the
/// app may not look at the folders. Starts [near] a folder, if the person can get there.
Future<String?> chooseFolder(BuildContext context, {String? near}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _ChooseFolder(near)));

class _ChooseFolder extends StatefulWidget {
  const _ChooseFolder(this.near);
  final String? near;
  @override
  State<_ChooseFolder> createState() => _ChooseFolderState();
}

class _ChooseFolderState extends State<_ChooseFolder> {
  List<(String, String)> spots = [];
  String? folder, error;
  List<Item> dirs = [];
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Iterable<String> get _tops => [for (final x in spots) if (const {'storage', 'card'}.contains(x.$1)) x.$2];
  bool get top => folder == null || _tops.contains(folder);

  Future<void> _start() async {
    final l = await tried(context, places()) ?? [];
    if (!mounted) return;
    setState(() => spots = l);
    final near = widget.near;
    for (final x in [
      // Files from other apps lie in a private folder.
      if (near != null && _tops.any((s) => s == near || p.isWithin(s, near))) near,
      ...spots.where((x) => x.$1 == 'downloads').map((x) => x.$2),
      ..._tops,
    ]) {
      if (await go(x)) return;
    }
  }

  /// Shows a folder. False when it cannot be read.
  Future<bool> go(String to) async {
    final turn = ++_turn;
    try {
      final l = await ask('list', {'path': to}) as List;
      if (!mounted || turn != _turn) return true;
      setState(() {
        folder = to;
        error = null;
        dirs = sorted([for (final x in l) if (x['dir'] as bool) Item(id: x['path'], name: x['name'], dir: true, size: null)], SortBy.name, false);
      });
      return true;
    } catch (e) {
      if (mounted && turn == _turn) setState(() => error = explain(e));
      return false;
    }
  }

  void up() {
    if (!top) go(p.dirname(folder!));
  }

  Future<void> create() async {
    final into = folder!;
    final name = await showDialog<String>(context: context, builder: (_) => const _NewFolder());
    if (name == null || !mounted) return;
    final d = await tried(context, Directory(p.join(into, name)).create());
    if (d != null && mounted) await go(d.path);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final spot = spots.where((x) => x.$2 == folder).firstOrNull;
    return PopScope(
      canPop: top,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) up();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close), tooltip: t('cancel')),
          title: Text(t('chooseFolder')),
          actions: [
            IconButton(onPressed: folder == null ? null : create, icon: const Icon(Icons.create_new_folder_outlined), tooltip: t('newFolder')),
            PopupMenuButton<String>(
              onSelected: go,
              tooltip: t('places'),
              icon: const Icon(Icons.menu_open),
              itemBuilder: (_) => [
                for (final x in spots)
                  PopupMenuItem(
                      value: x.$2, child: Row(children: [Icon(placeIcons[x.$1], size: 21), const SizedBox(width: 12), Flexible(child: Text(placeName(x)))])),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                IconButton(onPressed: top ? null : up, icon: const Icon(Icons.arrow_upward), tooltip: t('up')),
                Expanded(
                  child: Text(folder == null ? '' : (spot == null ? shownFolder(folder!) : placeName(spot)),
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
            if (error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Hint(error!, icon: Icons.error_outline, warn: true)),
            const Divider(),
            Expanded(
              child: folder != null && dirs.isEmpty
                  ? Center(child: Text(t('noFolders'), style: TextStyle(color: cs.onSurfaceVariant)))
                  : ListView.builder(
                      itemCount: dirs.length,
                      itemBuilder: (_, i) => ListTile(
                        leading: FileIcon(name: dirs[i].name, dir: true),
                        title: Text(dirs[i].name, maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () => go(dirs[i].id),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                  onPressed: folder == null ? null : () => Navigator.pop(context, folder), icon: const Icon(Icons.check, size: 20), label: Text(t('useFolder'))),
            ),
          ]),
        ),
      ),
    );
  }
}

class _NewFolder extends StatefulWidget {
  const _NewFolder();
  @override
  State<_NewFolder> createState() => _NewFolderState();
}

class _NewFolderState extends State<_NewFolder> {
  final c = TextEditingController();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void go() {
    final name = cleanName(c.text);
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(t('newFolder')),
        content: SizedBox(
            width: 360, child: TextField(controller: c, autofocus: true, onSubmitted: (_) => go(), decoration: InputDecoration(labelText: t('folderName')))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
          FilledButton(onPressed: go, child: Text(t('create'))),
        ],
      );
}
