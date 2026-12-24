import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core.dart';
import '../files.dart';
import '../state.dart';
import '../text.dart';
import 'keys.dart';
import 'parts.dart';

class OpenPage extends StatefulWidget {
  const OpenPage({super.key, required this.onKeys});
  final VoidCallback onKeys;
  @override
  State<OpenPage> createState() => OpenPageState();
}

class OpenPageState extends State<OpenPage> {
  final pass = TextEditingController();
  String? path, folder, error;
  Map<String, dynamic>? info, opened;
  Job? job;

  @override
  void dispose() {
    pass.dispose();
    super.dispose();
  }

  void _show(String? file) => setState(() {
        path = file;
        info = null;
        opened = null;
        error = null;
      });

  Future<void> load(String file) async {
    if (job != null) return;
    pass.clear();
    _show(file);
    try {
      final i = await ask('inspect', {'path': file});
      final d = phone ? null : await outputFolder(file);
      if (mounted && path == file) setState(() { info = i as Map<String, dynamic>; folder = d; });
    } catch (e) {
      if (mounted && path == file) setState(() => error = explain(e));
    }
  }

  Future<void> pick() async {
    final f = await tried(context, pickOne());
    if (f != null) await load(f);
  }

  void reset() {
    pass.clear();
    _show(null);
  }

  Future<void> go() async {
    if (job != null) return;
    final lock = info!['lock'];
    if (lock == 'password' && pass.text.isEmpty) return setState(() => error = errorText('need_password'));
    if (lock == 'key') {
      if (app.me == null) return setState(() => error = t('noKey'));
      if (!await ensureUnlocked(context)) return;
    }
    final j = Job();
    setState(() { job = j; error = null; });
    try {
      final r = await j.run('unpack', {
        'path': path,
        'dest': folder ?? await outputFolder(path),
        'password': lock == 'password' ? pass.text : null,
      });
      await publish(r['path'] as String);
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
    final entries = (i?['entries'] as List?)?.where((e) => e['dir'] != true).toList();
    final lock = i?['lock'];
    return Page2(
      title: t('openTitle'),
      sub: t('openSub'),
      main: Panel(children: [
        Row(children: [
          Icon(iconFor(path!), size: 26),
          const SizedBox(width: 12),
          Expanded(child: Text(p.basename(path!), style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
          if (job == null) TextButton(onPressed: pick, child: Text(t('other'))),
        ]),
        if (i != null) ...[
          Hint(t(switch (lock) { 'password' => 'lockedPassword', 'key' => 'lockedKey', _ => 'notLocked' }),
              icon: lock == 'none' ? Icons.lock_open : Icons.lock_outline),
          const Divider(height: 24),
          if (entries == null)
            Hint(t('hidden'))
          else ...[
            for (final e in entries.take(200)) FileRow(name: e['name'], detail: bytes(e['size'] as int)),
            if ((i['count'] as int) > 200 && entries.length > 200) Hint(t('more', [(i['count'] as int) - 200])),
          ],
        ] else if (error == null)
          const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator()),
        if (i == null && error != null) Hint(error!, icon: Icons.error_outline, warn: true),
      ]),
      side: i == null
          ? null
          : opened != null
              ? _result(context)
              : Panel(children: [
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
                  SaveTo(folder: folder, onChanged: (d) => setState(() => folder = d)),
                  if (error != null) Hint(error!, icon: Icons.error_outline, warn: true),
                  const SizedBox(height: 16),
                  if (job != null)
                    Working(job!)
                  else
                    FilledButton.icon(onPressed: go, icon: const Icon(Icons.unarchive_outlined, size: 20), label: Text(t('extract'))),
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
      Hint(savedWhere(o['path']), icon: Icons.folder_outlined),
      if (skipped.isNotEmpty) Hint(t('skipped', [skipped.length, skipped.take(5).join(', ')]), icon: Icons.info_outline),
      ResultButtons(paths: [o['path']], onAgain: reset, shareable: false),
    ]);
  }
}
