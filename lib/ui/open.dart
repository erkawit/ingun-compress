import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core.dart';
import '../files.dart';
import '../state.dart';
import '../text.dart';
import 'folder.dart';
import 'keys.dart';
import 'parts.dart';
import 'table.dart';

class OpenPage extends StatefulWidget {
  const OpenPage({super.key, required this.onKeys});
  final VoidCallback onKeys;
  @override
  State<OpenPage> createState() => OpenPageState();
}

class OpenPageState extends State<OpenPage> {
  final pass = TextEditingController();
  String? path, folder, error;

  /// On Android, a folder that only the system can write to, and its name.
  ({String address, String name})? tree;
  Map<String, dynamic>? info, opened;

  /// The folder shown inside the archive, such as `a/b/`, and what is in it.
  String at = '';
  List<Item> items = [];
  Set<String> chosen = {};
  Job? job;

  @override
  void dispose() {
    pass.dispose();
    super.dispose();
  }

  void _show(String? file) => setState(() {
        path = file;
        folder = null;
        tree = null;
        info = null;
        opened = null;
        error = null;
        at = '';
        items = [];
        chosen = {};
      });

  Future<void> load(String file) async {
    if (job != null) return say(context, t('waitForJob'));
    pass.clear();
    _show(file);
    try {
      final i = await ask('inspect', {'path': file});
      final d = phone ? null : await outputFolder(file);
      if (mounted && path == file) setState(() { info = i as Map<String, dynamic>; folder = d; _enter(''); });
    } catch (e) {
      if (mounted && path == file) setState(() => error = explain(e));
    }
  }

  /// Fills [items] with one folder of the archive.
  void _enter(String folder) {
    at = folder;
    chosen = {};
    final files = <String, int>{}, dirs = <String, int>{};
    for (final e in info!['entries'] as List? ?? []) {
      final name = (e['name'] as String).replaceAll('\\', '/').replaceFirst(RegExp(r'^(\./)+'), '');
      if (!name.startsWith(at) || name.length == at.length) continue;
      final rest = name.substring(at.length);
      final cut = rest.indexOf('/');
      final size = e['size'] as int;
      if (cut >= 0 || e['dir'] == true) {
        final d = cut >= 0 ? rest.substring(0, cut) : rest;
        if (d.isNotEmpty) dirs[d] = (dirs[d] ?? 0) + size;
      } else {
        files[rest] = size;
      }
    }
    items = [
      for (final d in dirs.entries) Item(id: '$at${d.key}/', name: d.key, dir: true, size: d.value),
      for (final f in files.entries) Item(id: '$at${f.key}', name: f.key, dir: false, size: f.value),
    ];
  }

  void up() {
    if (at.isEmpty) return;
    final i = at.lastIndexOf('/', at.length - 2);
    setState(() => _enter(at.substring(0, i + 1)));
  }

  Future<void> pick() async {
    final f = await tried(context, pickOne());
    if (f != null) await load(f);
  }

  void reset() {
    pass.clear();
    _show(null);
  }

  /// Android: any folder where the app may write, otherwise one that the system asks for.
  Future<void> choose() async {
    final of = path;
    if (await tried(context, mayWrite()) ?? false) {
      if (!mounted) return;
      final d = await chooseFolder(context, near: folder ?? p.dirname(path!));
      if (d != null && mounted && path == of) setState(() { folder = d; tree = null; });
    } else {
      if (!mounted) return;
      final d = await tried(context, pickTree());
      if (d != null && mounted && path == of) setState(() { tree = d; folder = null; });
    }
  }

  Future<void> go() async {
    if (job != null) return;
    final lock = info!['lock'];
    if (lock == 'password' && pass.text.isEmpty) return setState(() => error = errorText('need_password'));
    if (lock == 'key') {
      if (app.me == null) return setState(() => error = t('noKey'));
      if (!await ensureUnlocked(context)) return;
    }
    final j = Job(), to = folder, system = tree;
    setState(() { job = j; error = null; });
    try {
      final r = await j.run('unpack', {
        'path': path,
        'dest': to ?? await outputFolder(path),
        'password': lock == 'password' ? pass.text : null,
        'only': chosen.toList(),
      });
      if (android && to != null) {
        await announce(r['path'] as String);
        r['place'] = r['path'];
      } else {
        r['place'] = await publish(r['path'] as String, to: system?.address);
      }
      pass.clear();
      if (mounted) setState(() => opened = r as Map<String, dynamic>);
    } catch (e) {
      if (mounted && !(e is CoreError && e.code == 'cancelled')) setState(() => error = explain(e));
    } finally {
      if (mounted) setState(() => job = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = info;
    if (path == null) {
      return Page2(
        title: t('openTitle'),
        sub: t('openSub'),
        main: DropZone(
          icon: Icons.unarchive_outlined,
          text: t(phone ? 'pickArchiveHint' : 'dropArchive'),
          onTap: pick,
          buttons: [FilledButton.icon(onPressed: pick, icon: const Icon(Icons.file_open_outlined, size: 20), label: Text(t('pickArchive')))],
        ),
      );
    }
    final lock = i?['lock'];
    final cs = Theme.of(context).colorScheme;
    return Page2(
      title: t('openTitle'),
      sub: t('openSub'),
      main: LayoutBuilder(builder: (context, box) {
        final top = [
          Row(children: [
            Icon(iconFor(path!), size: 26),
            const SizedBox(width: 12),
            Expanded(child: Text(p.basename(path!), style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
            if (job == null) TextButton(onPressed: pick, child: Text(t('other'))),
          ]),
          if (i != null)
            Hint(t(switch (lock) { 'password' => 'lockedPassword', 'key' => 'lockedKey', _ => 'notLocked' }),
                icon: lock == 'none' ? Icons.lock_open : Icons.lock_outline)
          else if (error == null)
            const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator())
          else
            Hint(error!, icon: Icons.error_outline, warn: true),
        ];
        if (i == null || i['entries'] == null) return Panel(children: [...top, if (i != null) ...[const Divider(height: 24), Hint(t('hidden'))]]);
        final table = ItemTable(
          items: items,
          place: '$path/$at',
          chosen: chosen,
          times: false,
          empty: t('emptyFolder'),
          onChosen: (s) {
            if (job == null && opened == null) setState(() => chosen = s);
          },
          onOpen: (x) {
            if (x.dir) setState(() => _enter(x.id));
          },
          onUp: up,
        );
        return Material(
          color: cs.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: cs.outlineVariant)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: top)),
            if (at.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 18, 6),
                child: Row(children: [
                  IconButton(onPressed: up, icon: const Icon(Icons.arrow_upward), tooltip: t('up')),
                  const SizedBox(width: 4),
                  Expanded(child: Text(at, maxLines: 1, overflow: TextOverflow.ellipsis)),
                ]),
              ),
            const Divider(),
            // Inside a page that scrolls, the table keeps a height of its own.
            if (box.hasBoundedHeight) Expanded(child: table) else SizedBox(height: min(420, headHeight + 1 + items.length * rowHeight(context)), child: table),
          ]),
        );
      }),
      side: i == null
          ? null
          : opened != null
              ? _result(context)
              : Panel(foot: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Hint(error!, icon: Icons.error_outline, warn: true)),
                  if (job != null)
                    Working(job!)
                  else
                    FilledButton.icon(onPressed: go, icon: const Icon(Icons.unarchive_outlined, size: 20), label: Text(chosen.isEmpty ? t(items.isEmpty ? 'extract' : 'extractAll') : t('extractChosen', [chosen.length]))),
                ]), children: [
                  if (lock == 'password') ...[
                    PasswordField(control: pass, label: t('password'), onSubmit: go, autofocus: !phone),
                    const SizedBox(height: 16),
                  ],
                  if (lock == 'key' && app.me == null) ...[
                    Hint(t('needOwnKeyToOpen'), icon: Icons.key_outlined),
                    const SizedBox(height: 10),
                    OutlinedButton(onPressed: widget.onKeys, child: Text(t('goKeys'))),
                    const SizedBox(height: 16),
                  ],
                  SaveTo(
                    folder: android ? tree?.name ?? shownFolder(folder ?? 'Download/IngUn Compress') : folder,
                    onChanged: (d) => setState(() => folder = d),
                    // Not while it is on its way to the folder chosen before.
                    choose: android ? () { if (job == null) choose(); } : null,
                  ),
                ]),
    );
  }

  Widget _result(BuildContext context) {
    final o = opened!;
    final cs = Theme.of(context).colorScheme;
    final from = o['from'] as Map<String, dynamic>?;
    final skipped = (o['skipped'] as List).cast<String>();
    final known = from == null ? null : app.person(from['id']);
    final mine = from != null && from['id'] == app.me?.id;
    return Panel(children: [
      Row(children: [
        Icon(Icons.check_circle, color: cs.primary, size: 28),
        const SizedBox(width: 10),
        Text(t('done'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 14),
      SelectableText(p.basename(o['path']), style: const TextStyle(fontWeight: FontWeight.w600)),
      Text(t('extracted', [o['files'], bytes(o['bytes'] as int)])),
      if (from != null) ...[
        const SizedBox(height: 12),
        if (mine)
          Hint(t('fromMe'), icon: Icons.verified_user_outlined)
        else if (known != null)
          Row(children: [
            Icon(Icons.verified_user, color: cs.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(t('fromKnown', [known.name]), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600))),
          ])
        else ...[
          Text(t('fromUnknown'), style: TextStyle(color: cs.error, fontWeight: FontWeight.w600)),
          Hint(t('fromUnknownSub', [from['fingerprint']])),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () async {
            await addPerson(context, from['key']);
            if (mounted) setState(() {});
          }, child: Text(t('addSender'))),
        ],
      ],
      Hint(android && (tree ?? folder) != null ? t('savedIn', [tree?.name ?? shownFolder(folder!)]) : savedWhere(o['path']), icon: Icons.folder_outlined),
      if (skipped.isNotEmpty) Hint(t('skipped', [skipped.length, skipped.take(5).join(', ')]), icon: Icons.info_outline),
      // Without a place there is nothing to lead to but this app's private copy.
      ResultButtons(paths: [if (o['place'] != null) o['path']], place: o['place'], onAgain: reset, shareable: false),
    ]);
  }
}
