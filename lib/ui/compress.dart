import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core.dart';
import '../files.dart';
import '../state.dart';
import '../text.dart';
import 'parts.dart';

enum Lock { none, password, person }

const _formats = {
  Lock.none: ['zip', '7z', 'tar.gz', 'tar.xz', 'tar.zst', 'tar'],
  Lock.password: ['ingun', 'zip', '7z'],
  Lock.person: ['ingun'],
};

class CompressPage extends StatefulWidget {
  const CompressPage({super.key, required this.onKeys});
  final VoidCallback onKeys;
  @override
  State<CompressPage> createState() => CompressPageState();
}

class CompressPageState extends State<CompressPage> {
  final files = <Picked>[];
  final name = TextEditingController(), pass = TextEditingController(), pass2 = TextEditingController();
  Lock lock = Lock.none;
  final format = {Lock.none: 'zip', Lock.password: 'ingun', Lock.person: 'ingun'};
  String level = 'normal';
  String? to, folder, error;
  bool named = false;
  Job? job;
  Map<String, dynamic>? made;

  @override
  void dispose() {
    for (final c in [name, pass, pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> add(List<String> paths) async {
    if (job != null) return say(context, t('waitForJob'));
    if (made != null) reset();
    for (final x in paths) {
      if (files.any((f) => f.path == x)) continue;
      final f = Picked(x, await FileSystemEntity.isDirectory(x), await sizeOf(x));
      if (!mounted) return;
      setState(() => files.add(f));
    }
    if (files.isEmpty) return;
    folder ??= phone ? null : await outputFolder(files.first.path);
    if (!named) name.text = files.length == 1 ? (files.first.dir ? files.first.name : p.basenameWithoutExtension(files.first.path)) : 'IngUn';
    if (mounted) setState(() => error = null);
  }

  /// Starts over with these, unlike [add].
  Future<void> begin(List<String> paths) async {
    if (job == null) reset();
    await add(paths);
  }

  void reset() => setState(() {
        files.clear();
        made = null;
        error = null;
        folder = null;
        named = false;
        name.clear();
        pass.clear();
        pass2.clear();
      });

  Future<void> go() async {
    final me = app.me;
    final to = app.person(this.to ?? '');
    Object how = 'none';
    if (lock == Lock.password) {
      final bad = NewPassword.problem(pass.text, pass2.text);
      if (bad != null) return setState(() => error = bad);
      how = {'password': pass.text};
    } else if (lock == Lock.person) {
      if (me == null) return setState(() => error = t('needOwnKey'));
      if (to == null) return setState(() => error = t('chooseRecipient'));
      if (!await ensureUnlocked(context)) return;
      how = {
        'person': {'to': to.key, 'me': me.id}
      };
    }
    final j = Job();
    setState(() { job = j; error = null; });
    try {
      final f = format[lock]!;
      var n = cleanName(name.text);
      if (n.isEmpty) n = 'IngUn';
      final dir = folder ?? await outputFolder(files.first.path);
      final r = await j.run('pack', {
        'inputs': [for (final x in files) x.path],
        'output': p.join(dir, '$n.$f'),
        'format': f,
        'level': level,
        'lock': how,
      });
      r['place'] = await publish(r['path'] as String);
      pass.clear();
      pass2.clear();
      if (mounted) setState(() => made = r as Map<String, dynamic>);
    } catch (e) {
      if (mounted && !(e is CoreError && e.code == 'cancelled')) setState(() => error = explain(e));
    } finally {
      if (mounted) setState(() => job = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = job != null;
    final total = files.fold(0, (a, f) => a + f.size);
    return Page2(
      title: t('compressTitle'),
      sub: t('compressSub'),
      main: files.isEmpty
          ? DropZone(
              icon: Icons.compress,
              text: t(phone ? 'pickFilesHint' : 'dropFiles'),
              onTap: pick,
              buttons: [
                FilledButton.icon(onPressed: pick, icon: const Icon(Icons.add, size: 20), label: Text(t('addFiles'))),
                if (!phone) OutlinedButton.icon(onPressed: pickDir, icon: const Icon(Icons.folder_outlined, size: 20), label: Text(t('addFolder'))),
              ],
            )
          : ListPanel(
              head: Row(children: [
                Expanded(child: Text(t('nItems', [files.length, bytes(total)]), style: const TextStyle(fontWeight: FontWeight.w600))),
                if (!busy && made == null) ...[
                  IconButton(onPressed: pick, icon: const Icon(Icons.note_add_outlined), tooltip: t('addFiles')),
                  if (!phone) IconButton(onPressed: pickDir, icon: const Icon(Icons.create_new_folder_outlined), tooltip: t('addFolder')),
                  IconButton(onPressed: reset, icon: const Icon(Icons.delete_sweep_outlined), tooltip: t('clear')),
                ],
              ]),
              count: files.length,
              row: (i) {
                final f = files[i];
                return FileRow(
                    name: f.name,
                    dir: f.dir,
                    detail: bytes(f.size),
                    onRemove: busy || made != null ? null : () => files.length == 1 ? reset() : setState(() => files.remove(f)));
              }),
      side: files.isEmpty
          ? null
          : made != null
              ? _result(context)
              : Panel(foot: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Hint(error!, icon: Icons.error_outline, warn: true)),
                  if (busy)
                    Working(job!)
                  else
                    FilledButton.icon(
                      onPressed: go,
                      icon: Icon(lock == Lock.none ? Icons.compress : Icons.lock_outline, size: 20),
                      label: Text(t(lock == Lock.none ? 'doCompress' : 'doLock')),
                    ),
                ]), children: [
                  AbsorbPointer(absorbing: busy, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _choices(context))),
                ]),
    );
  }

  Future<void> pick() async => add(await tried(context, pickFiles()) ?? []);
  Future<void> pickDir() async {
    final d = await pickFolder();
    if (d != null) await add([d]);
  }

  List<Widget> _choices(BuildContext context) {
    final f = format[lock]!;
    return [
      Label(t('protect')),
      Choice(
        value: lock,
        options: {Lock.none: t('lockNone'), Lock.password: t('lockPassword'), Lock.person: t('lockPerson')},
        onChanged: (v) => setState(() { lock = v; error = null; }),
      ),
      Hint(t(switch (lock) { Lock.none => 'lockNoneSub', Lock.password => 'lockPasswordSub', Lock.person => 'lockPersonSub' })),
      const SizedBox(height: 16),
      if (lock == Lock.password) ...[
        NewPassword(first: pass, second: pass2),
        Hint(t('passwordAdvice'), icon: Icons.info_outline),
        const SizedBox(height: 16),
      ],
      if (lock == Lock.person) ...[
        if (app.me == null || app.people.isEmpty) ...[
          Hint(t(app.me == null ? 'needOwnKey' : 'noContacts'), icon: Icons.key_outlined),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: widget.onKeys, child: Text(t('goKeys'))),
        ] else
          DropdownButtonFormField<String>(
            initialValue: app.person(to ?? '')?.id,
            isExpanded: true,
            decoration: InputDecoration(labelText: t('recipient')),
            items: [for (final x in app.people) DropdownMenuItem(value: x.id, child: Text(x.name, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() { to = v; error = null; }),
          ),
        const SizedBox(height: 16),
      ],
      if (_formats[lock]!.length > 1) ...[
        DropdownButtonFormField<String>(
          key: ValueKey(lock),
          initialValue: f,
          isExpanded: true,
          itemHeight: null,
          decoration: InputDecoration(labelText: t('format')),
          selectedItemBuilder: (_) => [for (final x in _formats[lock]!) Text('.$x')],
          items: [
            for (final x in _formats[lock]!)
              DropdownMenuItem(
                value: x,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('.$x', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(t(x == 'zip' && lock == Lock.password ? 'f_zipLocked' : 'f_$x'),
                        style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ]),
                ),
              ),
          ],
          onChanged: (v) => setState(() => format[lock] = v!),
        ),
        if (lock == Lock.password && f == 'zip') Hint(t('zipNames'), icon: Icons.info_outline),
        const SizedBox(height: 16),
      ],
      if (f != 'tar') ...[
        Label(t('level')),
        Choice(value: level, options: {'fast': t('fast'), 'normal': t('normal'), 'max': t('max')}, onChanged: (v) => setState(() => level = v)),
        const SizedBox(height: 16),
      ],
      TextField(
        controller: name,
        onChanged: (_) => named = true,
        decoration: InputDecoration(labelText: t('fileName'), suffixText: '.$f', helperText: lock == Lock.none ? null : t('nameSeen')),
      ),
      const SizedBox(height: 16),
      SaveTo(folder: folder, onChanged: (d) => setState(() => folder = d)),
    ];
  }

  Widget _result(BuildContext context) {
    final m = made!;
    final from = m['from'] as int, size = m['to'] as int;
    final path = m['path'] as String;
    final less = from == 0 ? 0 : ((1 - size / from) * 100).floor();
    final skipped = (m['skipped'] as List).cast<String>();
    final cs = Theme.of(context).colorScheme;
    return Panel(children: [
      Row(children: [
        Icon(Icons.check_circle, color: cs.primary, size: 28),
        const SizedBox(width: 10),
        Text(t('done'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 14),
      SelectableText(p.basename(path), style: const TextStyle(fontWeight: FontWeight.w600)),
      Text('${bytes(from)} → ${bytes(size)}'),
      const SizedBox(height: 6),
      if (less > 0)
        Text(t('saved', [less]), style: TextStyle(color: cs.primary, fontSize: 22, fontWeight: FontWeight.w700))
      else
        Hint(t('notSmaller')),
      Hint(savedWhere(path), icon: Icons.folder_outlined),
      if (size > 18 * 1024 * 1024) Hint(t('bigForMail'), icon: Icons.mail_outline),
      if (skipped.isNotEmpty) Hint(t('skipped', [skipped.length, skipped.take(5).join(', ')]), icon: Icons.info_outline),
      ResultButtons(paths: [path], place: m['place'], onAgain: reset),
    ]);
  }
}
