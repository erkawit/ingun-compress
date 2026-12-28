import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core.dart';
import '../files.dart';
import '../state.dart';
import '../text.dart';
import 'parts.dart';
import 'table.dart';

const placeIcons = {
  'home': Icons.home_outlined,
  'desktop': Icons.desktop_windows_outlined,
  'downloads': Icons.download_outlined,
  'documents': Icons.description_outlined,
  'pictures': Icons.image_outlined,
  'drive': Icons.storage_outlined,
  'camera': Icons.photo_camera_outlined,
  'storage': Icons.smartphone,
  'card': Icons.sd_card_outlined,
};

/// What to call one of the [places].
String placeName((String, String) x) => switch (x.$1) {
      'drive' => x.$2 == '/' ? t('thisDisk') : (p.basename(x.$2).isEmpty ? x.$2 : p.basename(x.$2)),
      final kind => t('p_$kind'),
    };

/// The folders of this device: where the app starts when nothing was handed to it.
class BrowsePage extends StatefulWidget {
  const BrowsePage({super.key, required this.onCompress, required this.onExtract, required this.onShrink, required this.onPick, this.active = true});
  final ValueChanged<List<String>> onCompress, onShrink;
  final ValueChanged<String> onExtract;

  /// Chooses files through the system instead, when this app may not look at the folders.
  final VoidCallback onPick;

  /// Whether this page is the one in sight.
  final bool active;
  @override
  State<BrowsePage> createState() => BrowsePageState();
}

class BrowsePageState extends State<BrowsePage> with WidgetsBindingObserver {
  final address = TextEditingController(), search = TextEditingController();
  List<(String, String)> spots = [];

  /// Unknown until the system has answered.
  bool? allowed;
  String? folder;
  List<Item> all = [], items = [];
  Set<String> chosen = {};
  final back = <String>[];
  bool busy = true;
  String? error;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    address.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final may = await tried(context, mayBrowse()) ?? false;
    if (!mounted) return;
    setState(() => allowed = may);
    if (!may) return;
    final l = await tried(context, places()) ?? [];
    if (!mounted) return;
    setState(() => spots = l);
    String? of(String kind) => spots.where((x) => x.$1 == kind).firstOrNull?.$2;
    // A Mac asks for permission before showing Downloads, so it starts at home.
    final first = Platform.isMacOS ? of('home') : of('downloads') ?? of('home');
    for (final x in [app.folder, first, of('home'), of('storage'), of('drive')].nonNulls) {
      if (await go(x, remember: false)) return;
    }
  }

  /// Permission may have come or gone while another app was in front, and so may files.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (phone && state == AppLifecycleState.resumed) _again();
  }

  Future<void> _again() async {
    final may = await mayBrowse();
    if (!mounted) return;
    if (may && folder != null && allowed == true) {
      await refresh();
    } else if (may != allowed || may && !busy) {
      await _start();
    }
  }

  /// Shows a folder. False when it cannot be read.
  Future<bool> go(String to, {bool remember = true}) async {
    final turn = ++_turn;
    setState(() => busy = true);
    try {
      final l = await ask('list', {'path': to}) as List;
      if (!mounted || turn != _turn) return true;
      if (remember && folder != null && folder != to) back.add(folder!);
      setState(() {
        if (folder != to) search.clear();
        folder = to;
        address.text = to;
        error = null;
        busy = false;
        all = sorted([
          for (final x in l)
            Item(
              id: x['path'],
              name: x['name'],
              dir: x['dir'],
              size: x['dir'] as bool ? null : x['size'],
              time: x['time'] == null ? null : DateTime.fromMillisecondsSinceEpoch((x['time'] as int) * 1000),
            ),
        ], SortBy.name, false);
        _filter();
      });
      if (app.folder != to) {
        app.folder = to;
        app.save();
      }
      return true;
    } catch (e) {
      if (mounted && turn == _turn) setState(() { busy = false; error = explain(e); });
      return false;
    }
  }

  void _filter() {
    final s = search.text.trim().toLowerCase();
    items = s.isEmpty ? all : [for (final x in all) if (x.name.toLowerCase().contains(s)) x];
    chosen = chosen.intersection({for (final x in items) x.id});
  }

  Future<void> refresh() async {
    if (folder != null) await go(folder!, remember: false);
  }

  /// Whether nothing is above this folder, or nothing that a phone lets anyone see.
  bool get top => folder == null || p.dirname(folder!) == folder || phone && spots.any((x) => const {'storage', 'card'}.contains(x.$1) && x.$2 == folder);

  void up() {
    if (!top) go(p.dirname(folder!));
  }

  void goBack() {
    if (back.isNotEmpty) go(back.removeLast(), remember: false);
  }

  Future<void> open(Item x) async {
    if (x.dir) {
      await go(x.id);
    } else if (archiveExt.contains(extOf(x.name))) {
      widget.onExtract(x.id);
    } else {
      await tried(context, openWithSystem(x.id));
    }
  }

  List<Item> get _chosen => [for (final x in items) if (chosen.contains(x.id)) x];

  bool _archive(List<Item> l) => l.length == 1 && !l.single.dir && archiveExt.contains(extOf(l.single.name));
  bool _pictures(List<Item> l) => l.isNotEmpty && l.every((x) => !x.dir && pictureExt.contains(extOf(x.name)));

  Future<void> menu(Item x, Offset at) async {
    // The click may just have changed what is chosen.
    final l = _chosen.any((y) => y.id == x.id) ? _chosen : [x];
    final paths = [for (final y in l) y.id];
    PopupMenuItem<VoidCallback> item(IconData icon, String text, VoidCallback f) => PopupMenuItem(
          value: f,
          height: 42,
          child: Row(children: [Icon(icon, size: 20), const SizedBox(width: 12), Text(text)]),
        );
    final explorer = await hasExplorer();
    if (!mounted) return;
    final f = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromLTRB(at.dx, at.dy, at.dx, at.dy),
      items: [
        if (l.length == 1) item(x.dir ? Icons.folder_open : Icons.open_in_new, t('openItem'), () => open(x)),
        item(Icons.compress, t('doCompress'), () => widget.onCompress(paths)),
        if (_archive(l)) item(Icons.unarchive_outlined, t('extract'), () => widget.onExtract(x.id)),
        if (_pictures(l)) item(Icons.photo_size_select_large, t('pictures'), () => widget.onShrink(paths)),
        const PopupMenuDivider(),
        if (explorer)
          item(Icons.folder_outlined, t('showInExplorer'), () => tried(context, showInExplorer(x.id)))
        else
          item(Icons.folder_outlined, t('showInFolder'), () => tried(context, reveal(x.id))),
        item(Icons.copy, t('copyPath'), () => copyText(context, paths.join('\n'), t('copied'))),
      ],
    );
    if (mounted) f?.call();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final l = _chosen;
        final cs = Theme.of(context).colorScheme;
        final wide = box.maxWidth >= 860;
        final paths = [for (final x in l) x.id];
        final find = TextField(
          controller: search,
          onChanged: (_) => setState(_filter),
          decoration: InputDecoration(
            isDense: true,
            hintText: t('search'),
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(onPressed: () => setState(() { search.clear(); _filter(); }), icon: const Icon(Icons.close, size: 18), tooltip: t('clear')),
          ),
        );
        if (phone) return _phone(context, l, find);
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Wrap(spacing: 10, runSpacing: 10, children: [
                  FilledButton.icon(
                      onPressed: l.isEmpty ? null : () => widget.onCompress(paths), icon: const Icon(Icons.compress, size: 20), label: Text(t('doCompress'))),
                  OutlinedButton.icon(
                      onPressed: _archive(l) ? () => widget.onExtract(l.single.id) : null,
                      icon: const Icon(Icons.unarchive_outlined, size: 20),
                      label: Text(t('extract'))),
                  OutlinedButton.icon(
                      onPressed: _pictures(l) ? () => widget.onShrink(paths) : null,
                      icon: const Icon(Icons.photo_size_select_large, size: 20),
                      label: Text(t('pictures'))),
                ]),
              ),
              if (wide) SizedBox(width: 280, child: find),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              IconButton(onPressed: back.isEmpty ? null : goBack, icon: const Icon(Icons.arrow_back), tooltip: t('back')),
              IconButton(onPressed: top ? null : up, icon: const Icon(Icons.arrow_upward), tooltip: t('up')),
              IconButton(onPressed: refresh, icon: const Icon(Icons.refresh), tooltip: t('refresh')),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: address,
                  onSubmitted: (s) => go(s.trim()),
                  decoration: InputDecoration(isDense: true, prefixIcon: const Icon(Icons.folder_open, size: 20), hintText: t('address')),
                ),
              ),
            ]),
            if (!wide) ...[
              const SizedBox(height: 10),
              Row(children: [
                PopupMenuButton<String>(
                  onSelected: go,
                  tooltip: t('places'),
                  icon: const Icon(Icons.menu_open),
                  itemBuilder: (_) => [for (final x in spots) PopupMenuItem(value: x.$2, child: Text(placeName(x)))],
                ),
                const SizedBox(width: 6),
                Expanded(child: find),
              ]),
            ],
            if (error != null) Hint(error!, icon: Icons.error_outline, warn: true),
            const SizedBox(height: 12),
            Expanded(
              child: Material(
                color: cs.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: cs.outlineVariant)),
                clipBehavior: Clip.antiAlias,
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (wide) ...[
                    SizedBox(
                      width: 210,
                      child: ListView(padding: const EdgeInsets.all(8), children: [
                        for (final x in spots)
                          ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            selected: x.$2 == folder,
                            selectedTileColor: cs.primaryContainer,
                            selectedColor: cs.onPrimaryContainer,
                            leading: Icon(placeIcons[x.$1], size: 21),
                            title: Text(placeName(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5)),
                            onTap: () => go(x.$2),
                          ),
                      ]),
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(
                    child: ItemTable(
                      items: items,
                      place: folder,
                      autofocus: true,
                      chosen: chosen,
                      onChosen: (s) => setState(() => chosen = s),
                      onOpen: open,
                      onUp: up,
                      onMenu: menu,
                      empty: busy ? t('loading') : t(search.text.isEmpty ? 'emptyFolder' : 'nothingFound'),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            Text(_status(l), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)),
          ]),
        );
      });

  /// Leaves the room to the files: what can be done with them appears once some are chosen.
  Widget _phone(BuildContext context, List<Item> l, Widget find) {
    if (allowed == null) return const SizedBox();
    if (allowed == false) {
      return Page2(
        title: t('files'),
        sub: t('browseTitle'),
        main: Panel(children: [
          Hint(t('browseWhy'), icon: Icons.folder_open),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => tried(context, askToBrowse()), child: Text(t('browseAllow'))),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: widget.onPick, child: Text(t('browsePick'))),
        ]),
      );
    }
    final cs = Theme.of(context).colorScheme;
    final paths = [for (final x in l) x.id];
    final spot = spots.where((x) => x.$2 == folder).firstOrNull;
    return PopScope(
      canPop: !widget.active || l.isEmpty && top,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        l.isEmpty ? up() : setState(() => chosen = {});
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Row(children: [
            IconButton(onPressed: top ? null : up, icon: const Icon(Icons.arrow_upward), tooltip: t('up')),
            Expanded(
              child: Text(folder == null ? '' : (spot == null ? p.basename(folder!) : placeName(spot)),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            IconButton(onPressed: refresh, icon: const Icon(Icons.refresh), tooltip: t('refresh')),
            PopupMenuButton<String>(
              onSelected: go,
              tooltip: t('places'),
              icon: const Icon(Icons.menu_open),
              itemBuilder: (_) => [
                for (final x in spots)
                  PopupMenuItem(value: x.$2, child: Row(children: [Icon(placeIcons[x.$1], size: 21), const SizedBox(width: 12), Flexible(child: Text(placeName(x)))])),
              ],
            ),
          ]),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: find),
        if (error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Hint(error!, icon: Icons.error_outline, warn: true)),
        const SizedBox(height: 8),
        Expanded(
          child: ItemTable(
            items: items,
            place: folder,
            chosen: chosen,
            onChosen: (s) => setState(() => chosen = s),
            opens: (x) => archiveExt.contains(extOf(x.name)),
            onOpen: open,
            onUp: up,
            empty: busy ? t('loading') : t(search.text.isEmpty ? 'emptyFolder' : 'nothingFound'),
          ),
        ),
        if (l.isNotEmpty)
          Material(
            color: cs.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_status(l), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)),
                const SizedBox(height: 8),
                Wrap(spacing: 10, runSpacing: 8, children: [
                  FilledButton.icon(onPressed: () => widget.onCompress(paths), icon: const Icon(Icons.compress, size: 20), label: Text(t('doCompress'))),
                  if (_archive(l))
                    OutlinedButton.icon(
                        onPressed: () => widget.onExtract(l.single.id), icon: const Icon(Icons.unarchive_outlined, size: 20), label: Text(t('extract'))),
                  if (_pictures(l))
                    OutlinedButton.icon(
                        onPressed: () => widget.onShrink(paths), icon: const Icon(Icons.photo_size_select_large, size: 20), label: Text(t('pictures'))),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }

  String _status(List<Item> l) {
    final use = l.isEmpty ? items : l;
    final dirs = use.where((x) => x.dir).length;
    final size = use.fold(0, (a, x) => a + (x.size ?? 0));
    return t(l.isEmpty ? 'inFolder' : 'isChosen', [dirs, use.length - dirs, bytes(size)]);
  }
}
